CREATE TABLE patients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    age INTEGER NOT NULL CHECK (age >= 0 AND age <= 150),
    gender TEXT NOT NULL,
    contact TEXT NOT NULL,
    address TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Create index for better query performance
CREATE INDEX idx_patients_updated_at ON patients(updated_at);
CREATE INDEX idx_patients_name ON patients(name);

-- 3. Trigger to auto-update updated_at
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER patients_updated_at
    BEFORE UPDATE ON patients
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at();

-- 4. Insert sample data
INSERT INTO patients (name, age, gender, contact, address) VALUES
    ('John Doe', 45, 'Male', '555-0101', '123 Main St'),
    ('Jane Smith', 32, 'Female', '555-0102', '456 Oak Ave'),
    ('Bob Johnson', 58, 'Male', '555-0103', '789 Pine Rd'),
    ('Alice Williams', 28, 'Female', '555-0104', '321 Elm St'),
    ('Charlie Brown', 65, 'Male', '555-0105', '654 Maple Dr');

-- 5. Grant permissions (adjust username as needed)
GRANT SELECT, INSERT, UPDATE, DELETE ON patients TO postgres;


-- Verification queries
SELECT COUNT(*) as total_patients FROM patients;
SELECT * FROM patients ORDER BY created_at DESC LIMIT 5;