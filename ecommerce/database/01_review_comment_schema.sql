-- ============================================================
-- ST0525 DBS CA1 - Review & Comment schema
-- Adds two NEW tables only. Existing tables are NOT modified.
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
    CONSTRAINT chk_review_text   CHECK (length(btrim(review_text)) > 0),
    -- Assumption: one review per member per product (editable via update_review)
    CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id)
);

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
    created_at        TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_comment_member FOREIGN KEY (member_id) REFERENCES public.member(id),
    -- Deleting a review removes all its comments
    CONSTRAINT fk_comment_review FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE,
    CONSTRAINT chk_comment_text  CHECK (length(btrim(comment_text)) > 0),

    -- Lets the self-FK below guarantee a reply sits in the SAME review as its parent
    CONSTRAINT uq_comment_id_review UNIQUE (id, review_id),
    -- Deleting a comment removes its whole reply sub-tree
    CONSTRAINT fk_comment_parent FOREIGN KEY (parent_comment_id, review_id)
        REFERENCES public.comment(id, review_id) ON DELETE CASCADE
);

CREATE INDEX idx_comment_review ON public.comment(review_id);
CREATE INDEX idx_comment_parent ON public.comment(parent_comment_id);
