CREATE TYPE enrollment_status AS ENUM ('ativa', 'encerrada');
ALTER TABLE enrollments ADD COLUMN status enrollment_status DEFAULT 'ativa' NOT NULL;
ALTER TABLE enrollments ADD COLUMN closed_at TIMESTAMP WITH TIME ZONE DEFAULT NULL;
ALTER TABLE enrollments ADD COLUMN replaced_by_id UUID DEFAULT NULL;
CREATE INDEX enrollments_replaced_by_id_index ON enrollments (replaced_by_id);
ALTER TABLE enrollments ADD CONSTRAINT enrollments_ref_replaced_by_id FOREIGN KEY (replaced_by_id) REFERENCES enrollments (id) ON DELETE SET NULL;
ALTER TABLE enrollments ADD CONSTRAINT enrollments_closed_when_encerrada CHECK (((status = 'ativa') AND (closed_at IS NULL)) OR ((status = 'encerrada') AND (closed_at IS NOT NULL)));
