-- ============================================================
-- ST0525 DBS CA1 - Review & Comment schema
-- Adds two NEW tables only. Existing tables are NOT modified.
--
-- Design summary
--   member 1 ──< review >── 1 product
--   review 1 ──< comment
--   comment 1 ──< comment   (self-reference: replies / nested threads)
--   member 1 ──< comment
--
-- Assumptions (also documented in the report)
--   A1. A member may review a product only if they have at least one
--       sale_order with status 'COMPLETED' that contains that product.
--   A2. One review per member per product. Because a member can order the
--       same product many times, the review reflects their overall opinion
--       and is kept up to date with update_review instead of duplicated.
--   A3. Ratings are whole numbers from 1 to 5.
--   A4. Comments are not editable (brief). A comment that already has
--       replies is SOFT-deleted (text hidden, row kept) so other members'
--       replies are not lost; a comment with no replies is HARD-deleted.
--   A5. Deleting a review deletes all of its comments (ON DELETE CASCADE).
--   A6. Members are never hard-deleted by the app, so member FKs use the
--       default NO ACTION to protect review/comment history.
-- ============================================================

DROP TABLE IF EXISTS public.comment CASCADE;
DROP TABLE IF EXISTS public.review  CASCADE;

-- ------------------------------------------------------------
-- REVIEW: a member's rating + text for a product they bought
-- ------------------------------------------------------------
CREATE TABLE public.review (
    id          SERIAL PRIMARY KEY,
    member_id   INTEGER      NOT NULL,
    product_id  INTEGER      NOT NULL,
    rating      INTEGER      NOT NULL,
    review_text TEXT         NOT NULL,
    created_at  TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_review_member  FOREIGN KEY (member_id)  REFERENCES public.member(id),
    CONSTRAINT fk_review_product FOREIGN KEY (product_id) REFERENCES public.product(id),
    CONSTRAINT chk_review_rating CHECK (rating BETWEEN 1 AND 5),
    CONSTRAINT chk_review_text   CHECK (length(btrim(review_text)) BETWEEN 1 AND 1000),
    CONSTRAINT chk_review_dates  CHECK (updated_at >= created_at),
    -- A2: one review per member per product (editable via update_review)
    CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id)
);

-- Product page lists reviews by product; "my reviews" lists by member
-- (member_id is already the leading column of uq_review_member_product).
CREATE INDEX idx_review_product ON public.review(product_id);

-- ------------------------------------------------------------
-- COMMENT: top-level comment on a review, or a reply to another
-- comment (self-referencing parent_comment_id => nested threads)
-- ------------------------------------------------------------
CREATE TABLE public.comment (
    id                SERIAL PRIMARY KEY,
    review_id         INTEGER NOT NULL,
    member_id         INTEGER NOT NULL,
    parent_comment_id INTEGER,                    -- NULL = top-level comment
    comment_text      TEXT    NOT NULL,
    is_deleted        BOOLEAN NOT NULL DEFAULT FALSE,   -- A4 soft delete
    created_at        TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    deleted_at        TIMESTAMP WITHOUT TIME ZONE,

    CONSTRAINT fk_comment_member FOREIGN KEY (member_id) REFERENCES public.member(id),
    -- A5: deleting a review removes all its comments
    CONSTRAINT fk_comment_review FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE,
    CONSTRAINT chk_comment_text  CHECK (length(btrim(comment_text)) BETWEEN 1 AND 500),
    CONSTRAINT chk_comment_not_self_parent CHECK (parent_comment_id IS NULL OR parent_comment_id <> id),
    -- deleted_at must be filled in exactly when the comment is soft-deleted
    CONSTRAINT chk_comment_deleted CHECK (
        (is_deleted = FALSE AND deleted_at IS NULL) OR
        (is_deleted = TRUE  AND deleted_at IS NOT NULL)
    ),

    -- Lets the composite self-FK below guarantee a reply sits in the
    -- SAME review as its parent (a reply can never "jump" reviews)
    CONSTRAINT uq_comment_id_review UNIQUE (id, review_id),
    CONSTRAINT fk_comment_parent FOREIGN KEY (parent_comment_id, review_id)
        REFERENCES public.comment(id, review_id) ON DELETE CASCADE
);

CREATE INDEX idx_comment_review ON public.comment(review_id);
CREATE INDEX idx_comment_parent ON public.comment(parent_comment_id);
CREATE INDEX idx_comment_member ON public.comment(member_id);
