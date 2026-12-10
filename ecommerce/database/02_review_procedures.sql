-- ============================================================
-- ST0525 DBS CA1 - Review stored procedures & functions
--
--   create_review            PROCEDURE  (C)
--   get_reviews              FUNCTION   (R)
--   update_review            PROCEDURE  (U)
--   delete_review            PROCEDURE  (D)
--   get_reviewable_products  FUNCTION   (helper for the create page)
--
-- All validation and business rules live here, NOT in Node.js.
-- Errors are raised with custom SQLSTATE codes so the application
-- can map them to HTTP status codes and show the message as-is:
--   U0400 -> 400 Bad Request   (invalid input)
--   U0403 -> 403 Forbidden     (not allowed / not the owner)
--   U0404 -> 404 Not Found     (member / product / review missing)
--   U0409 -> 409 Conflict      (duplicate review)
--
-- Every routine can be run directly in pgAdmin, e.g.
--   CALL create_review(2, 1, 5, 'Love this bottle!');
--   SELECT * FROM get_reviews(2);
--   CALL update_review(2, 1, 4, 'Still good after a month.');
--   CALL delete_review(2, 1);
-- ============================================================


-- ------------------------------------------------------------
-- create_review
--   Creates a review for a product the member has bought in a
--   COMPLETED order. Returns the new review id via p_review_id.
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE public.create_review(
    IN    p_member_id   INTEGER,
    IN    p_product_id  INTEGER,
    IN    p_rating      INTEGER,
    IN    p_review_text TEXT,
    INOUT p_review_id   INTEGER DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_text   TEXT := btrim(p_review_text);
    v_status VARCHAR(10);
BEGIN
    -- 1. Member must exist
    IF p_member_id IS NULL OR NOT EXISTS (SELECT 1 FROM public.member WHERE id = p_member_id) THEN
        RAISE EXCEPTION 'Member does not exist.' USING ERRCODE = 'U0404';
    END IF;

    -- 2. Product must be chosen and exist
    IF p_product_id IS NULL THEN
        RAISE EXCEPTION 'Please select a product to review.' USING ERRCODE = 'U0400';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.product WHERE id = p_product_id) THEN
        RAISE EXCEPTION 'Product % does not exist.', p_product_id USING ERRCODE = 'U0404';
    END IF;

    -- 3. Rating 1..5
    IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION 'Rating must be a whole number from 1 to 5.' USING ERRCODE = 'U0400';
    END IF;

    -- 4. Review text: required, max 1000 characters
    IF v_text IS NULL OR v_text = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.' USING ERRCODE = 'U0400';
    END IF;
    IF length(v_text) > 1000 THEN
        RAISE EXCEPTION 'Review text cannot exceed 1000 characters (currently %).', length(v_text)
            USING ERRCODE = 'U0400';
    END IF;

    -- 5. Business rule: member must have a COMPLETED order containing the product
    IF NOT EXISTS (
        SELECT 1
        FROM public.sale_order so
        JOIN public.sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id   = p_member_id
          AND soi.product_id = p_product_id
          AND so.status      = 'COMPLETED'
    ) THEN
        -- Give a more helpful message when an order exists but is not completed
        SELECT so.status INTO v_status
        FROM public.sale_order so
        JOIN public.sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id = p_member_id AND soi.product_id = p_product_id
        ORDER BY so.order_datetime DESC
        LIMIT 1;

        IF v_status IS NOT NULL THEN
            RAISE EXCEPTION 'You can only review this product after your order is completed (current status: %).', v_status
                USING ERRCODE = 'U0403';
        END IF;
        RAISE EXCEPTION 'You can only review products you have purchased.' USING ERRCODE = 'U0403';
    END IF;

    -- 6. One review per member per product
    IF EXISTS (SELECT 1 FROM public.review WHERE member_id = p_member_id AND product_id = p_product_id) THEN
        RAISE EXCEPTION 'You have already reviewed this product. Please update your existing review instead.'
            USING ERRCODE = 'U0409';
    END IF;

    INSERT INTO public.review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, v_text)
    RETURNING id INTO p_review_id;

EXCEPTION
    -- Two requests at the same instant could both pass step 6;
    -- the UNIQUE constraint is the final safety net.
    WHEN unique_violation THEN
        RAISE EXCEPTION 'You have already reviewed this product. Please update your existing review instead.'
            USING ERRCODE = 'U0409';
END;
$$;


-- ------------------------------------------------------------
-- get_reviews
--   Retrieve reviews filtered by member and/or product.
--   * get_reviews(member_id)        -> "My Reviews" page
--   * get_reviews(NULL, product_id) -> reviews on a product page
--   Includes product details, author, edit flag and live comment count.
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_reviews(
    p_member_id  INTEGER DEFAULT NULL,
    p_product_id INTEGER DEFAULT NULL
)
RETURNS TABLE (
    review_id     INTEGER,
    member_id     INTEGER,
    username      VARCHAR,
    product_id    INTEGER,
    product_name  VARCHAR,
    product_type  VARCHAR,
    rating        INTEGER,
    review_text   TEXT,
    created_at    TIMESTAMP,
    updated_at    TIMESTAMP,
    is_edited     BOOLEAN,
    comment_count BIGINT
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF p_member_id IS NULL AND p_product_id IS NULL THEN
        RAISE EXCEPTION 'A member or a product must be specified to retrieve reviews.' USING ERRCODE = 'U0400';
    END IF;
    IF p_member_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.member m WHERE m.id = p_member_id) THEN
        RAISE EXCEPTION 'Member does not exist.' USING ERRCODE = 'U0404';
    END IF;
    IF p_product_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.product p WHERE p.id = p_product_id) THEN
        RAISE EXCEPTION 'Product % does not exist.', p_product_id USING ERRCODE = 'U0404';
    END IF;

    RETURN QUERY
    SELECT r.id,
           r.member_id,
           m.username,
           r.product_id,
           p.name,
           p.product_type,
           r.rating,
           r.review_text,
           r.created_at,
           r.updated_at,
           (r.updated_at > r.created_at),
           COUNT(c.id)                          -- only visible (not deleted) comments
    FROM public.review r
    JOIN public.member  m ON m.id = r.member_id
    JOIN public.product p ON p.id = r.product_id
    LEFT JOIN public.comment c ON c.review_id = r.id AND c.is_deleted = FALSE
    WHERE (p_member_id  IS NULL OR r.member_id  = p_member_id)
      AND (p_product_id IS NULL OR r.product_id = p_product_id)
    GROUP BY r.id, m.username, p.name, p.product_type
    ORDER BY r.updated_at DESC, r.id DESC;
END;
$$;


-- ------------------------------------------------------------
-- update_review
--   Only the review author may update. Refreshes updated_at.
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE public.update_review(
    IN p_member_id   INTEGER,
    IN p_review_id   INTEGER,
    IN p_rating      INTEGER,
    IN p_review_text TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_owner_id INTEGER;
    v_text     TEXT := btrim(p_review_text);
BEGIN
    IF p_review_id IS NULL THEN
        RAISE EXCEPTION 'Review id is required.' USING ERRCODE = 'U0400';
    END IF;

    SELECT member_id INTO v_owner_id FROM public.review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review % does not exist.', p_review_id USING ERRCODE = 'U0404';
    END IF;

    -- Access control: only the author can modify
    IF p_member_id IS NULL OR v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only update your own reviews.' USING ERRCODE = 'U0403';
    END IF;

    IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION 'Rating must be a whole number from 1 to 5.' USING ERRCODE = 'U0400';
    END IF;
    IF v_text IS NULL OR v_text = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.' USING ERRCODE = 'U0400';
    END IF;
    IF length(v_text) > 1000 THEN
        RAISE EXCEPTION 'Review text cannot exceed 1000 characters (currently %).', length(v_text)
            USING ERRCODE = 'U0400';
    END IF;

    UPDATE public.review
    SET rating      = p_rating,
        review_text = v_text,
        updated_at  = NOW()
    WHERE id = p_review_id;
END;
$$;


-- ------------------------------------------------------------
-- delete_review
--   Only the review author may delete. All comments (and replies)
--   on the review are removed through ON DELETE CASCADE.
--   Returns how many comments were removed via p_deleted_comments.
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE public.delete_review(
    IN    p_member_id        INTEGER,
    IN    p_review_id        INTEGER,
    INOUT p_deleted_comments INTEGER DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_owner_id INTEGER;
BEGIN
    IF p_review_id IS NULL THEN
        RAISE EXCEPTION 'Review id is required.' USING ERRCODE = 'U0400';
    END IF;

    SELECT member_id INTO v_owner_id FROM public.review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review % does not exist.', p_review_id USING ERRCODE = 'U0404';
    END IF;

    IF p_member_id IS NULL OR v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own reviews.' USING ERRCODE = 'U0403';
    END IF;

    SELECT COUNT(*) INTO p_deleted_comments FROM public.comment WHERE review_id = p_review_id;

    DELETE FROM public.review WHERE id = p_review_id;   -- comments cascade
END;
$$;


-- ------------------------------------------------------------
-- get_reviewable_products
--   Products the member bought in a COMPLETED order, with a flag
--   showing whether they have already reviewed it. Used to build
--   the product drop-down on /review/create.
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_reviewable_products(p_member_id INTEGER)
RETURNS TABLE (
    product_id           INTEGER,
    product_name         VARCHAR,
    product_type         VARCHAR,
    times_ordered        BIGINT,
    last_completed_order TIMESTAMP,
    review_id            INTEGER
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF p_member_id IS NULL OR NOT EXISTS (SELECT 1 FROM public.member m WHERE m.id = p_member_id) THEN
        RAISE EXCEPTION 'Member does not exist.' USING ERRCODE = 'U0404';
    END IF;

    RETURN QUERY
    SELECT p.id,
           p.name,
           p.product_type,
           COUNT(DISTINCT so.id),
           MAX(so.order_datetime),
           r.id
    FROM public.sale_order so
    JOIN public.sale_order_item soi ON soi.sale_order_id = so.id
    JOIN public.product p           ON p.id = soi.product_id
    LEFT JOIN public.review r       ON r.product_id = p.id AND r.member_id = p_member_id
    WHERE so.member_id = p_member_id
      AND so.status    = 'COMPLETED'
    GROUP BY p.id, p.name, p.product_type, r.id
    ORDER BY MAX(so.order_datetime) DESC;
END;
$$;
