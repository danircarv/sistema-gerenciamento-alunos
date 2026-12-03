ALTER TABLE students ADD COLUMN cpf_hash TEXT DEFAULT NULL;
ALTER TABLE students ADD CONSTRAINT students_cpf_hash_key UNIQUE (cpf_hash);
