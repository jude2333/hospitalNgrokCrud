import express from 'express';
import cors from 'cors';
import pkg from 'pg';
import dotenv from 'dotenv';
dotenv.config();

const { Pool } = pkg;

const app = express();
const PORT = process.env.PORT || 5000;

// PostgreSQL connection
const pool = new Pool({
  connectionString: process.env.DATABASE_URL || 
    'postgresql://postgres:root@localhost:5432/hospital_db',
  max: 20,
  ssl: process.env.NODE_ENV === 'production' ? { rejectUnauthorized: false } : false
});

app.use(cors());
app.use(express.json());

// Logging middleware
app.use((req, res, next) => {
  console.log(`${new Date().toISOString()} - ${req.method} ${req.path}`);
  next();
});

// ============================================
// HEALTH CHECK
// ============================================
app.get('/health', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ 
      status: 'healthy',
      timestamp: new Date().toISOString(),
      message: 'Backend API is running. PowerSync handles reads.'
    });
  } catch (error) {
    res.status(500).json({ status: 'unhealthy', error: error.message });
  }
});

// ============================================
// WRITE OPERATIONS (PowerSync uploads here)
// ============================================

// CREATE patient
app.post('/api/patients', async (req, res) => {
  const client = await pool.connect();
  try {
    const { id, name, age, gender, contact, address } = req.body;

    if (!name || !age || !gender || !contact) {
      return res.status(400).json({ 
        error: 'Missing required fields: name, age, gender, contact' 
      });
    }

    await client.query('BEGIN');

    const query = id 
      ? 'INSERT INTO patients (id, name, age, gender, contact, address) VALUES ($1, $2, $3, $4, $5, $6) RETURNING *'
      : 'INSERT INTO patients (name, age, gender, contact, address) VALUES ($1, $2, $3, $4, $5) RETURNING *';
    
    const params = id 
      ? [id, name, age, gender, contact, address || '']
      : [name, age, gender, contact, address || ''];

    const result = await client.query(query, params);

    await client.query('COMMIT');

    console.log(`✅ Created patient: ${result.rows[0].id}`);
    
    // PowerSync will automatically detect this change and sync to all clients
    res.status(201).json(result.rows[0]);

  } catch (error) {
    await client.query('ROLLBACK');
    console.error('❌ Create error:', error);
    res.status(500).json({ error: error.message });
  } finally {
    client.release();
  }
});

// UPDATE patient
app.put('/api/patients/:id', async (req, res) => {
  const client = await pool.connect();
  try {
    const { id } = req.params;
    const { name, age, gender, contact, address } = req.body;

    await client.query('BEGIN');

    const result = await client.query(
      `UPDATE patients 
       SET name = $1, age = $2, gender = $3, contact = $4, address = $5
       WHERE id = $6
       RETURNING *`,
      [name, age, gender, contact, address, id]
    );

    if (result.rows.length === 0) {
      await client.query('ROLLBACK');
      return res.status(404).json({ error: 'Patient not found' });
    }

    await client.query('COMMIT');

    console.log(`✅ Updated patient: ${id}`);
    
    // PowerSync detects update and syncs automatically
    res.json(result.rows[0]);

  } catch (error) {
    await client.query('ROLLBACK');
    console.error('❌ Update error:', error);
    res.status(500).json({ error: error.message });
  } finally {
    client.release();
  }
});

// DELETE patient
app.delete('/api/patients/:id', async (req, res) => {
  const client = await pool.connect();
  try {
    const { id } = req.params;

    await client.query('BEGIN');

    const result = await client.query(
      'DELETE FROM patients WHERE id = $1 RETURNING id',
      [id]
    );

    if (result.rows.length === 0) {
      await client.query('ROLLBACK');
      return res.status(404).json({ error: 'Patient not found' });
    }

    await client.query('COMMIT');

    console.log(`✅ Deleted patient: ${id}`);
    
    // PowerSync detects deletion and syncs automatically
    res.json({ message: 'Patient deleted', id });

  } catch (error) {
    await client.query('ROLLBACK');
    console.error('❌ Delete error:', error);
    res.status(500).json({ error: error.message });
  } finally {
    client.release();
  }
});

// ============================================
// BATCH OPERATIONS (PowerSync upload endpoint)
// ============================================
app.put('/api/patients', async (req, res) => {
  const client = await pool.connect();
  try {
    const operations = Array.isArray(req.body) ? req.body : [req.body];
    const results = [];

    await client.query('BEGIN');

    for (const op of operations) {
      const { id, name, age, gender, contact, address } = op;

      // Upsert operation
      const result = await client.query(
        `INSERT INTO patients (id, name, age, gender, contact, address)
         VALUES ($1, $2, $3, $4, $5, $6)
         ON CONFLICT (id) DO UPDATE SET
           name = EXCLUDED.name,
           age = EXCLUDED.age,
           gender = EXCLUDED.gender,
           contact = EXCLUDED.contact,
           address = EXCLUDED.address
         RETURNING *`,
        [id, name, age, gender, contact, address || '']
      );

      results.push(result.rows[0]);
    }

    await client.query('COMMIT');

    console.log(`✅ Batch operation: ${results.length} records`);
    res.json(results);

  } catch (error) {
    await client.query('ROLLBACK');
    console.error('❌ Batch error:', error);
    res.status(500).json({ error: error.message });
  } finally {
    client.release();
  }
});

// ============================================
// ERROR HANDLER
// ============================================
app.use((err, req, res, next) => {
  console.error('Unhandled error:', err);
  res.status(500).json({ error: 'Internal server error' });
});

// ============================================
// START SERVER
// ============================================
app.listen(PORT, () => {
  console.log(`🚀 Backend API running on http://localhost:${PORT}`);
  console.log(`📊 Health: http://localhost:${PORT}/health`);
  console.log(`⚠️  This API only handles WRITES`);
  console.log(`📖 PowerSync Cloud handles all READS automatically`);
});

process.on('SIGTERM', async () => {
  await pool.end();
  process.exit(0);
});