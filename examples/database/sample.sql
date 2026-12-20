CREATE TABLE customers (id INTEGER PRIMARY KEY, name TEXT, city TEXT, joined TEXT);
INSERT INTO customers VALUES
  (1, 'Ada Moreno', 'Lisbon', '2023-01-01'),
  (2, 'Ben Okafor', 'Amman', '2024-08-12'),
  (3, 'Chloe Martin', 'Lyon', '2025-03-23'),
  (4, 'Dev Patel', 'Porto', '2023-10-06'),
  (5, 'Elena Rossi', 'Turin', '2024-05-17'),
  (6, 'Farid Haddad', 'Lagos', '2025-12-28'),
  (7, 'Grace Kim', 'Seoul', '2023-07-11'),
  (8, 'Hugo Silva', 'Mumbai', '2024-02-22'),
  (9, 'Ines Costa', 'Lisbon', '2025-09-05'),
  (10, 'Jonas Weber', 'Amman', '2023-04-16'),
  (11, 'Kira Novak', 'Lyon', '2024-11-27'),
  (12, 'Liam Byrne', 'Porto', '2025-06-10'),
  (13, 'Maya Cohen', 'Turin', '2023-01-21'),
  (14, 'Noah Larsen', 'Lagos', '2024-08-04'),
  (15, 'Olga Petrova', 'Seoul', '2025-03-15'),
  (16, 'Priya Nair', 'Mumbai', '2023-10-26'),
  (17, 'Quinn Baker', 'Lisbon', '2024-05-09'),
  (18, 'Rosa Jimenez', 'Amman', '2025-12-20'),
  (19, 'Sam Osei', 'Lyon', '2023-07-03'),
  (20, 'Tara Walsh', 'Porto', '2024-02-14'),
  (21, 'Umar Aziz', 'Turin', '2025-09-25'),
  (22, 'Vera Lind', 'Lagos', '2023-04-08'),
  (23, 'Will Chen', 'Seoul', '2024-11-19'),
  (24, 'Yuki Sato', 'Mumbai', '2025-06-02');

CREATE TABLE products (id INTEGER PRIMARY KEY, name TEXT, category TEXT, price REAL, stock INTEGER);
INSERT INTO products VALUES
  (1, 'House blend', 'Beans', 14.50, 42),
  (2, 'Ethiopia Guji', 'Beans', 19.00, 18),
  (3, 'Colombia Huila', 'Beans', 17.50, 25),
  (4, 'Decaf Sumatra', 'Beans', 16.00, 12),
  (5, 'Pour-over cone', 'Brewers', 24.00, 30),
  (6, 'French press', 'Brewers', 38.00, 9),
  (7, 'Moka pot', 'Brewers', 42.00, 14),
  (8, 'Hand grinder', 'Gear', 65.00, 7),
  (9, 'Gooseneck kettle', 'Gear', 79.00, 5),
  (10, 'Pocket scale', 'Gear', 29.00, 16),
  (11, 'Paper filters', 'Gear', 6.50, 120),
  (12, 'Enamel mug', 'Gear', 12.00, 33);

-- 60 orders joined to the rows above, so every name is real.
CREATE TABLE orders (id INTEGER PRIMARY KEY, customer TEXT, product TEXT, quantity INTEGER, ordered TEXT);
INSERT INTO orders
  WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 60)
  SELECT i, customers.name, products.name, 1 + i * 7 % 4, date('2026-01-05', (i * 5) || ' days')
  FROM n
  JOIN customers ON customers.id = 1 + i * 13 % 24
  JOIN products ON products.id = 1 + i * 5 % 12;
