CREATE TYPE audit_action AS ENUM ('ver_cpf', 'cadastrar_aluno', 'editar_aluno', 'exportar_dados', 'anonimizar_aluno', 'excluir_aluno');
CREATE TABLE audit_events (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY NOT NULL,
    user_id UUID NOT NULL,
    student_id UUID DEFAULT NULL,
    action audit_action NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW() NOT NULL
);
CREATE INDEX audit_events_created_at_index ON audit_events (created_at);
ALTER TABLE students ADD COLUMN anonymized_at TIMESTAMP WITH TIME ZONE DEFAULT NULL;
ALTER TABLE students DROP CONSTRAINT students_registration_number_format;
ALTER TABLE students ADD CONSTRAINT students_registration_number_format CHECK ((anonymized_at IS NOT NULL) OR regexp_like(registration_number, '^[0-9]{7}$'));
ALTER TABLE students ADD CONSTRAINT students_anonymized_without_cpf CHECK ((anonymized_at IS NULL) OR ((cpf IS NULL) AND (cpf_hash IS NULL)));
