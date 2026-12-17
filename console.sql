CREATE TYPE status_vehicle AS ENUM ('Available', 'Rented', 'Maintenance', 'OutOfService');
CREATE TYPE status_booking AS ENUM ('Reserved', 'Confirmed', 'Canceled', 'Completed');
CREATE TYPE status_agreement AS ENUM ('Active', 'Closed', 'Overdue', 'Terminated');
CREATE TYPE status_payment AS ENUM ('Pending', 'Completed', 'Failed', 'Refunded');
CREATE TYPE status_policy AS ENUM ('Active', 'Expired', 'Claimed', 'Void');
CREATE TYPE status_vehicle_transfer AS ENUM ('Scheduled', 'InTransit', 'Completed', 'Cancelled');
CREATE TYPE status_traffic_violation AS ENUM ('Pending', 'ChargedToCustomer', 'Resolved', 'Contested');
CREATE TYPE status_damage_report AS ENUM ('Reported', 'UnderAssessment', 'Repairing', 'Repaired', 'Totaled');
CREATE TYPE type_discount AS ENUM ('Percentage', 'FlatAmount');
CREATE TYPE type_maintenance AS ENUM ('Routine', 'Repair', 'Bodywork', 'Cleaning'); -- maybe will change it
CREATE TYPE type_policy AS ENUM ('Basic', 'Collision', 'Comprehensive', 'Premium', 'Personal');
CREATE TYPE type_transaction AS ENUM ('Payment', 'Refund', 'Fine', 'Deposit');
CREATE TYPE type_company AS ENUM ('Maintenance', 'Insurance');
CREATE TYPE type_violation AS ENUM ('SpeedingHighway', 'SpeedingCity', 'IllegalParking', 'ZoneParking', 'RedLight', 'UsingMobile', 'IllegalTurn');
CREATE TYPE type_employee_role AS ENUM ('Manager', 'SalesAgent', 'Technician', 'FleetCoordinator', 'Inspector');
CREATE TYPE level_responsibility AS ENUM ('Branch', 'Regional', 'Executive');
CREATE TYPE severity_level AS ENUM ('Low', 'Medium', 'High');

CREATE TABLE "user" (
                        user_id bigserial primary key,
                        first_name varchar(100) NOT NULL CHECK (length(trim(first_name)) > 0),
                        last_name varchar(100) NOT NULL CHECK (length(trim(last_name)) > 0),
                        date_of_birth date NOT NULL CHECK (date_of_birth <= current_date - interval '18 years'),
                        phone varchar(20) NOT NULL CHECK (phone ~ '^[+]?[0-9][0-9 \-\(\)]{4,17}[0-9]$'),
                        email varchar(255) UNIQUE NOT NULL CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'),
                        created_at timestamptz DEFAULT current_timestamp
);

CREATE TABLE Customer (
                          customer_id bigserial primary key,
                          user_id bigint NOT NULL REFERENCES "user"(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
                          driver_license_number char(8) UNIQUE NOT NULL CHECK (driver_license_number ~ '^[A-Z]{1}[0-9]{7}'),
                          driver_license_expiry date NOT NULL CHECK (driver_license_expiry > current_date)
);

CREATE TABLE Branch (
                        branch_id bigserial primary key,
                        city varchar(100) NOT NULL,
                        country varchar(100) NOT NULL,
                        address varchar(255) NOT NULL,
                        phone varchar(20) UNIQUE NOT NULL CHECK (phone ~ '^[+]?[0-9][0-9 \-\(\)]{4,17}[0-9]$')
);

CREATE TABLE Employee (
    employee_id bigserial primary key,
    user_id bigint NOT NULL REFERENCES "user"(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
    branch_id bigint NOT NULL REFERENCES Branch (branch_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    role type_employee_role NOT NULL,
    salary decimal(10, 2) NOT NULL CHECK (salary > 0),
    hire_date date NOT NULL,
    CONSTRAINT chk_hire_date CHECK ( hire_date <= current_date )
);

CREATE TABLE VehicleModel (
                              model_id bigserial primary key,
                              make varchar(100) NOT NULL,
                              name varchar(100) NOT NULL,
                              body varchar(100) NOT NULL,
                              category_name varchar(50) NOT NULL,
                              doors int NOT NULL CHECK (doors > 0 AND doors < 10),
                              transmission varchar(100) NOT NULL,
                              daily_rate decimal(7, 2) NOT NULL CHECK (daily_rate > 0),
                              fuel_type varchar(50) NOT NULL
);

CREATE TABLE Vehicle (
    vehicle_id bigserial primary key,
    model_id bigint NOT NULL REFERENCES VehicleModel (model_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    branch_id bigint DEFAULT 1 NOT NULL REFERENCES Branch (branch_id) ON DELETE SET DEFAULT ON UPDATE CASCADE,
    vin char(17) UNIQUE NOT NULL CHECK (length(trim(vin)) > 0),
    year smallint NOT NULL,
    license_plate char(10) UNIQUE NOT NULL CHECK (license_plate ~ '^[A-Z]{2}-[0-9]{4}-[A-Z]{2}'),
    status status_vehicle NOT NULL,
    color varchar(20) NOT NULL,
    CONSTRAINT chk_year CHECK ( year >= 1900 AND year <= EXTRACT(year FROM current_date)::smallint + 1 )
);

CREATE TABLE Discount (
                          discount_id bigserial primary key,
                          code char(8) UNIQUE NOT NULL CHECK (code = UPPER(code)),
                          discount_type type_discount NOT NULL,
                          value integer not null,
                          expiry_date date NOT NULL
);

CREATE TABLE RentalBooking (
                               booking_id bigserial primary key,
                               customer_id bigint REFERENCES Customer (customer_id) ON DELETE SET NULL ON UPDATE CASCADE,
                               pickup_branch_id bigint REFERENCES Branch (branch_id) ON DELETE SET NULL ON UPDATE CASCADE,
                               return_branch_id bigint REFERENCES Branch (branch_id) ON DELETE SET NULL ON UPDATE CASCADE,
                               discount bigint REFERENCES Discount (discount_id) ON DELETE SET NULL ON UPDATE CASCADE,
                               model_id bigint NOT NULL REFERENCES VehicleModel (model_id) ON DELETE RESTRICT ON UPDATE CASCADE,
                               booking_date timestamptz NOT NULL,
                               pickup_date date NOT NULL,
                               return_date date,
                               booking_status status_booking NOT NULL,
                               additional_fees decimal(6, 2),
                               CONSTRAINT chk_booking_dates CHECK (return_date >= pickup_date),
                               CONSTRAINT chk_pickup_vs_booking CHECK (pickup_date >= booking_date::date),
                            CONSTRAINT chk_additional_fees CHECK ( additional_fees >= 0 )
);

CREATE TABLE RentalAgreement (
                                 agreement_id bigint primary key REFERENCES RentalBooking (booking_id) ON DELETE CASCADE ON UPDATE CASCADE,
                                 vehicle_id bigint REFERENCES Vehicle (vehicle_id) ON DELETE SET NULL ON UPDATE CASCADE,
                                 start_date date NOT NULL,
                                 end_date date NOT NULL,
                                 total_cost decimal(10, 2) NOT NULL,
                                 status status_agreement NOT NULL,
                                 CONSTRAINT chk_agreement_dates CHECK (end_date >= start_date)
);

CREATE TABLE VehicleTransfer (
    transfer_id bigserial primary key,
    vehicle_id bigint NOT NULL REFERENCES Vehicle (vehicle_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    agreement_id bigint REFERENCES RentalAgreement (agreement_id) ON DELETE SET NULL ON UPDATE CASCADE,
    authorized bigint REFERENCES Employee (employee_id) ON DELETE SET NULL ON UPDATE CASCADE,
    from_branch_id bigint NOT NULL REFERENCES Branch (branch_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    to_branch_id bigint NOT NULL REFERENCES Branch (branch_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    transfer_date date,
    status status_vehicle_transfer,
    CONSTRAINT chk_same_branch CHECK ( from_branch_id != to_branch_id )
);

CREATE TABLE TrafficViolation (
                                  violation_id bigserial primary key,
                                  agreement_id bigint NOT NULL REFERENCES RentalAgreement (agreement_id) ON DELETE RESTRICT ON UPDATE CASCADE,
                                  violation_type type_violation NOT NULL,
                                  violation_date timestamptz DEFAULT current_timestamp,
                                  fine_amount decimal(7, 2) NOT NULL,
                                  status status_traffic_violation NOT NULL
);

CREATE TABLE DamageReport (
                              damage_id bigserial primary key,
                              vehicle_id bigint REFERENCES Vehicle (vehicle_id) ON DELETE SET NULL ON UPDATE CASCADE,
                              agreement_id bigint NOT NULL REFERENCES RentalAgreement (agreement_id) ON DELETE RESTRICT ON UPDATE CASCADE,
                              employee_id bigint REFERENCES Employee (employee_id) ON DELETE SET NULL ON UPDATE CASCADE,
                              description varchar(255) NOT NULL,
                              severity severity_level NOT NULL,
                              repair_cost decimal (7, 2),
                              report_date timestamptz NOT NULL,
                              status status_damage_report NOT NULL,
                              CONSTRAINT chk_additional_fees CHECK ( repair_cost >= 0 )

);

CREATE TABLE Invoice (
    invoice_id bigserial primary key,
    agreement_id bigint UNIQUE NOT NULL REFERENCES RentalAgreement (agreement_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    invoice_date timestamptz DEFAULT current_timestamp,
    due_date date NOT NULL,
    base_amount decimal (7, 2) CHECK (base_amount >= 0),
    tax_amount decimal (7, 2) CHECK (tax_amount >= 0),
    additional_fees decimal (7, 2),
    total_amount decimal (10, 2) CHECK (total_amount >= 0),
    is_paid bool,
    CONSTRAINT check_due_date CHECK ( due_date >= invoice_date::date ),
    CONSTRAINT chk_additional_fees CHECK ( additional_fees >= 0 )
);

CREATE TABLE Transaction (
                             transaction_id bigserial primary key,
                             invoice_id bigint NOT NULL REFERENCES Invoice (invoice_id) ON DELETE RESTRICT ON UPDATE CASCADE,
                             transaction_date timestamptz NOT NULL,
                             description text,
                             transaction_type type_transaction NOT NULL
);

CREATE TABLE Payment (
                         payment_id bigint primary key REFERENCES Transaction (transaction_id) ON DELETE CASCADE ON UPDATE CASCADE,
                         card_four_last char(4),
                         gateway_token varchar(255),
                         method varchar(50),
                         provider varchar(50),
                         is_active bool
);

CREATE TABLE Company (
                         company_id bigserial primary key,
                         name varchar(100) NOT NULL,
                         address varchar(100) NOT NULL,
                         city varchar(100) NOT NULL,
                         country varchar(100) NOT NULL,
                         phone varchar(20) UNIQUE NOT NULL CHECK (phone ~ '^[+]?[0-9][0-9 \-\(\)]{4,17}[0-9]$'),
                         website varchar(255),
                         company_type type_company NOT NULL
);

CREATE TABLE Manager (
                         manager_id bigint primary key REFERENCES Employee (employee_id) ON DELETE CASCADE ON UPDATE CASCADE,
                         responsibility_level level_responsibility NOT NULL
);

CREATE TABLE InsurancePolicy (
                                 policy_id bigserial primary key,
                                 agreement_id bigint NOT NULL UNIQUE REFERENCES RentalAgreement (agreement_id) ON DELETE RESTRICT ON UPDATE CASCADE,
                                 manager_id bigint REFERENCES Manager (manager_id) ON DELETE SET NULL ON UPDATE CASCADE,
                                 company_id bigint NOT NULL REFERENCES Company (company_id) ON DELETE RESTRICT ON UPDATE CASCADE,
                                 policy_type type_policy NOT NULL,
                                 coverage_amount decimal(7, 2) NOT NULL,
                                 start_date timestamptz NOT NULL,
                                 end_date timestamptz NOT NULL,
                                 is_premium boolean NOT NULL DEFAULT false,
                                 status status_policy NOT NULL,
                                 CONSTRAINT chk_policy_duration CHECK (end_date >= start_date)
);

CREATE TABLE MaintenanceRecord (
                                   record_id bigserial primary key,
                                   vehicle_id bigint REFERENCES Vehicle (vehicle_id) ON DELETE SET NULL ON UPDATE CASCADE,
                                   manager_id bigint REFERENCES Manager (manager_id) ON DELETE SET NULL ON UPDATE CASCADE,
                                   company_id bigint REFERENCES Company (company_id) ON DELETE SET NULL ON UPDATE CASCADE,
                                   maintenance_type type_maintenance NOT NULL,
                                   service_date timestamptz NOT NULL,
                                   cost decimal(7, 2) CHECK (cost >= 0)
);

CREATE TABLE UserSession (
                             session_id uuid primary key,
                             user_id bigint NOT NULL REFERENCES "user"(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
                             login_time timestamptz NOT NULL DEFAULT now(),
                             logout_time timestamptz,
                             last_active timestamptz NOT NULL DEFAULT now(),
                             ip_address inet,
                             is_active boolean NOT NULL DEFAULT true,
                             CONSTRAINT chk_session_time CHECK (logout_time IS NULL OR logout_time >= login_time)
);

CREATE TABLE Review (
                        review_id bigserial primary key,
                        customer_id bigint REFERENCES Customer (customer_id) ON DELETE SET NULL ON UPDATE CASCADE,
                        agreement_id bigint UNIQUE NOT NULL REFERENCES RentalAgreement (agreement_id) ON DELETE RESTRICT ON UPDATE CASCADE,
                        rating int NOT NULL CHECK (rating BETWEEN 1 AND 5),
                        comment text NOT NULL,
                        review_date timestamptz NOT NULL
);

-- completed
INSERT INTO "user" (first_name, last_name, date_of_birth, phone, email)
SELECT
    mn.c1,
    s.c1,
    '1900-01-01',
    '000000000',
    lower(REPLACE(REPLACE(mn.c1, ' ', ''), '''', '') || '.' || REPLACE(REPLACE(s.c1, ' ', ''), '''', '') || floor(random()*1000000)::int || '@test.com')
FROM (SELECT c1 FROM male) mn CROSS JOIN (SELECT c1 FROM english) s
ORDER BY random()
LIMIT 250000;

-- completed
INSERT INTO "user" (first_name, last_name, date_of_birth, phone, email)
SELECT
    mn.c1,
    s.c1,
    '1900-01-01',
    '000000000',
    lower(REPLACE(REPLACE(mn.c1, ' ', ''), '''', '') || '.' || REPLACE(REPLACE(s.c1, ' ', ''), '''', '') || floor(random()*1000000)::int || '@test.com')
FROM (SELECT c1 FROM female) mn CROSS JOIN (SELECT c1 FROM english) s
ORDER BY random()
LIMIT 250000;

-- completed
UPDATE "user"
SET
    date_of_birth = (CURRENT_DATE - INTERVAL '18 years' - (random() * INTERVAL '70 years'))::date,
    phone = (ARRAY['070','071','072','075','076','077','078','079'])[floor(random()*8+1)]
        || LPAD(floor(random()*1000000)::text, 6, '0')
WHERE phone = '000000000' OR date_of_birth = '1900-01-01';

-- completed
INSERT INTO discount (code, discount_type, expiry_date, value)
WITH GeneratedData AS (
    SELECT
        -- 1. Generate the random code
        upper(substring(md5(random()::text) FROM 1 FOR 8)) AS gen_code,

        -- 2. Grab the ENUM as an array and pick a random index for EVERY row
        (enum_range(NULL::type_discount))[1 + floor(random() * array_length(enum_range(NULL::type_discount), 1))::int] AS gen_type,

        -- 3. Expiry date within 30 days
        CURRENT_DATE + (random() * INTERVAL '30 days') AS gen_expiry
    FROM generate_series(1, 1000)
)
SELECT
    gen_code,
    gen_type,
    gen_expiry,
    -- 4. Apply the exact value logic based on the type we just picked
    CASE
        WHEN gen_type = 'Percentage' THEN floor(random() * 15 + 5)::integer
        WHEN gen_type = 'FlatAmount' THEN (floor(random() * 10 + 1) * 5)::integer
        ELSE 0
    END
FROM GeneratedData;

-- completed
INSERT INTO VehicleModel (make, name, body, category_name, doors, transmission, daily_rate, fuel_type)
SELECT
    v.make,
    v.model,
    v.body,
    'Car' as category_name,
    v.doors,
    CASE
        WHEN v.transmission ILIKE '%Automatic%' THEN 'Automatic'
        WHEN v.transmission ILIKE '%Manual%' THEN 'Manual'
        ELSE 'Automatic'
        END as transmission,
    ROUND(
            v.price * (
                CASE
                    WHEN v.price < 30000 THEN 0.0015
                    WHEN v.price >= 30000 AND v.price < 50000 THEN 0.0018
                    WHEN v.price >= 50000 AND v.price < 80000 THEN 0.0022
                    ELSE 0.0025
                    END
                ), 2
    ),
    v.fuel
FROM vehicles_dataset v
WHERE v.make IS NOT NULL
  AND v.model IS NOT NULL
  AND v.body IS NOT NULL
  AND v.doors IS NOT NULL
  AND v.transmission IS NOT NULL
  AND v.fuel IS NOT NULL
  AND v.price IS NOT NULL
  AND v.price > 0;

-- completed
INSERT INTO VehicleModel (make, name, body, category_name, doors, transmission, daily_rate, fuel_type)
SELECT
    v.make,
    v.name,
    v.category_name,
    'Motorcycle',
    v.doors::int,
    v.transmission,
    v.daily_rate,
    v.fuel_type
FROM cleaned_bikes_data v;

-- completed
insert into Branch(city, country, address, phone)
select l.city as city, 'Macedonia' as country, l.address as address, '02' || LPAD(floor(random() * 10000000)::text, 7, '0') as phone from streets l;

-- completed
INSERT INTO Vehicle (model_id, branch_id, vin, year, license_plate, status, color)
SELECT
    model_id,
    branch_id,
    vin,
    year,
    license_plate,
    CASE
        WHEN r_status < 0.70 THEN 'Available'
        WHEN r_status < 0.90 THEN 'Rented'
        WHEN r_status < 0.95 THEN 'Maintenance'
        ELSE 'OutOfService'
        END::status_vehicle AS status,
    color
FROM (
         SELECT
             m.model_id,
             b.branch_id,
             upper(substring(md5(random()::text), 1, 17))                                        AS vin,
             (2020 + floor(random() * 6))::smallint                                               AS year,
             CASE
                 WHEN b.city ILIKE 'Skopje%'            THEN 'SK'
                 WHEN b.city ILIKE 'Bitola'             THEN 'BT'
                 WHEN b.city ILIKE 'Ohrid'              THEN 'OH'
                 WHEN b.city ILIKE 'Tetovo'             THEN 'TE'
                 WHEN b.city ILIKE 'Kumanovo'           THEN 'KU'
                 WHEN b.city ILIKE 'Strumica'           THEN 'SR'
                 WHEN b.city ILIKE 'Veles'              THEN 'VE'
                 WHEN b.city ILIKE 'Prilep'             THEN 'PP'
                 WHEN b.city ILIKE 'Kavadarci'          THEN 'KA'
                 WHEN b.city ILIKE 'Stip'               THEN 'ST'
                 WHEN b.city ILIKE 'Gostivar'           THEN 'GV'
                 WHEN b.city ILIKE 'Berovo'             THEN 'BE'
                 WHEN b.city ILIKE 'Bogdanci'           THEN 'BO'
                 WHEN b.city ILIKE 'Debar'              THEN 'DB'
                 WHEN b.city ILIKE 'Delcevo'            THEN 'DE'
                 WHEN b.city ILIKE 'Demir Hisar'        THEN 'DH'
                 WHEN b.city ILIKE 'Demir Kapija'       THEN 'DK'
                 WHEN b.city ILIKE 'Gevgelija'          THEN 'GE'
                 WHEN b.city ILIKE 'Kicevo'             THEN 'KI'
                 WHEN b.city ILIKE 'Kocani'             THEN 'KO'
                 WHEN b.city ILIKE 'Kratovo'            THEN 'KR'
                 WHEN b.city ILIKE 'Kriva Palanka'      THEN 'KP'
                 WHEN b.city ILIKE 'Krusevo'            THEN 'KS'
                 WHEN b.city ILIKE 'Makedonska Kamenica'THEN 'MK'
                 WHEN b.city ILIKE 'Makedonski Brod'    THEN 'MB'
                 WHEN b.city ILIKE 'Negotino'           THEN 'NE'
                 WHEN b.city ILIKE 'Probistip'          THEN 'PS'
                 WHEN b.city ILIKE 'Radovis'            THEN 'RA'
                 WHEN b.city ILIKE 'Resen'              THEN 'RE'
                 WHEN b.city ILIKE 'Struga'             THEN 'SU'
                 WHEN b.city ILIKE 'Struga'             THEN 'SU'
                 WHEN b.city ILIKE 'Sveti Nikole'       THEN 'SN'
                 WHEN b.city ILIKE 'Valandovo'          THEN 'VA'
                 WHEN b.city ILIKE 'Vinica'             THEN 'VI'
                 END
                 || '-' || LPAD(floor(random() * 10000)::text, 4, '0')
                 || '-' || chr(floor(65 + random() * 26)::int) || chr(floor(65 + random() * 26)::int) AS license_plate,
             random()                                                                              AS r_status,
             (ARRAY['White','Black','Silver','Yellow','Green','Orange','Brown','Blue','Red','Grey'])
                 [floor(random() * 10 + 1)]                                                       AS color
         FROM VehicleModel m CROSS JOIN Branch b
         WHERE random() < 0.1
     ) sub;

-- 18 godishen ne moze da ima driver_license_expiry pomalo od 10 godini
-- completed
INSERT INTO Customer (user_id, driver_license_number, driver_license_expiry)
WITH unique_gen AS (
    SELECT DISTINCT
        chr(65 + floor(random()*26)::int) ||
        LPAD(floor(random() * 10000000)::text, 7, '0') as license
    FROM generate_series(1, 550000)
    LIMIT 495000
),
     numbered_users AS (
         SELECT user_id,
                row_number() OVER (ORDER BY random()) as rn
         FROM "user"
         WHERE user_id NOT IN (SELECT user_id FROM Employee)
         LIMIT 495000
     ),
     numbered_licenses AS (
         SELECT license,
                row_number() OVER (ORDER BY random()) as rn
         FROM unique_gen
     )
SELECT
    nu.user_id,
    nl.license::char(8),
    (CURRENT_DATE + 1 + (random() * INTERVAL '10 years'))::date
FROM numbered_users nu
         JOIN numbered_licenses nl ON nu.rn = nl.rn;

-- completed
WITH role_pool AS (
    SELECT * FROM (VALUES
                       ('Manager'::type_employee_role,          60000, 85000, 1, 2),
                       ('FleetCoordinator'::type_employee_role, 48000, 58000, 2, 3),
                       ('Inspector'::type_employee_role,        35000, 42000, 2, 5),
                       ('Technician'::type_employee_role,       40000, 50000, 6, 7),
                       ('SalesAgent'::type_employee_role,       28000, 36000, 15, 13)
                  ) AS t(role_name, min_sal, max_sal, weight, min_per_branch)
),

     role_cdf AS (
         SELECT
             role_name,
             min_sal,
             max_sal,
             weight,
             sum(weight) OVER (ORDER BY role_name ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cum_w,
             sum(weight) OVER () AS total_w
         FROM role_pool
     ),

     branch_pool AS (
         SELECT branch_id, row_number() OVER (ORDER BY branch_id) - 1 AS b_seq
         FROM Branch
     ),

     branch_count AS (
         SELECT count(*)::int AS cnt FROM Branch
     ),

     min_assignments AS (
         SELECT
             b.branch_id,
             rp.role_name,
             rp.min_sal,
             rp.max_sal
         FROM Branch b
                  JOIN role_pool rp ON TRUE
                  CROSS JOIN generate_series(1, rp.min_per_branch)
     ),

     min_count AS (
         SELECT count(*) AS cnt FROM min_assignments
     ),

     extra_assignments AS (
         SELECT
             (SELECT branch_id
              FROM branch_pool bp, branch_count bc
              WHERE bp.b_seq = (s.n % bc.cnt)
             ) AS branch_id,
             r.role_name,
             r.min_sal,
             r.max_sal
         FROM generate_series(
                      1,
                      (SELECT 5000 - cnt FROM min_count)
              ) s(n)
                  CROSS JOIN LATERAL (
             SELECT role_name, min_sal, max_sal
             FROM role_cdf
             WHERE cum_w >= random() * total_w
             ORDER BY cum_w
             LIMIT 1
             ) r
     ),

     all_assignments AS (
         SELECT * FROM min_assignments
         UNION ALL
         SELECT * FROM extra_assignments
     ),

     final_assignments AS (
         SELECT *, row_number() OVER (ORDER BY random()) AS slot_rn
         FROM all_assignments
     ),

     random_users AS (
         SELECT u.user_id, row_number() OVER (ORDER BY random()) AS user_rn
         FROM "user" u
                  LEFT JOIN Customer c ON u.user_id = c.user_id
         WHERE c.customer_id IS NULL
         LIMIT 5000
     )

INSERT INTO Employee (user_id, branch_id, role, salary, hire_date)
SELECT
    ru.user_id,
    fa.branch_id,
    fa.role_name,
    ROUND((random() * (fa.max_sal - fa.min_sal) + fa.min_sal)::numeric, 2),
    (CURRENT_DATE - (random() * 1825 || ' days')::interval)::date
FROM random_users ru
         JOIN final_assignments fa ON ru.user_rn = fa.slot_rn;



-- completed
INSERT INTO Manager (manager_id, responsibility_level)
SELECT e.employee_id,
       CASE
           WHEN e.salary > 82000 THEN 'Executive'::level_responsibility
           WHEN e.salary > 75000 THEN 'Regional'::level_responsibility
           ELSE 'Branch'::level_responsibility
           END
FROM (
         SELECT employee_id, salary, branch_id, row_number() OVER (PARTITION BY branch_id ORDER BY salary DESC) as rank_in_branch
         FROM Employee
         WHERE role = 'Manager'
     ) e
WHERE e.rank_in_branch <= 2;

INSERT INTO Company (name, address, city, country, phone, website, company_type)
SELECT
    m.c1 as name,
    m.c2 as address,
    m.c3 as city,
    'Macedonia',
    m.c7 as phone,
    m.c8 as website,
    'Maintenance'
FROM maintenance m
WHERE m.c7 is not null;

INSERT INTO Company (name, address, city, country, phone, website, company_type)
SELECT
    i.c2 as name,
    i.c3 as address,
    i.c4 as city,
    i.c5 as country,
    i.c6 as phone,
    i.c7 as website,
    'Insurance'
FROM insurance i;

-- TODO cost treba da bide usoglaseno so tipot na maintenance. Routine kje bide poevtino od Repair
INSERT INTO MaintenanceRecord (vehicle_id, manager_id, company_id, maintenance_type, service_date, cost)
WITH settings AS (
    SELECT count(*) as total_v FROM Vehicle
),
     random_data AS (
         SELECT
             s as id,
             floor(random() * (SELECT total_v FROM settings))::int as random_offset,
             (ARRAY['Routine', 'Repair', 'Bodywork', 'Cleaning'])[floor(random()*4+1)]::type_maintenance as main_type
         FROM generate_series(1, 100000) s
     )
SELECT
    v.vehicle_id,
    m.manager_id,
    c.company_id,
    rd.main_type,
    (CURRENT_DATE - (random() * 730 || ' days')::interval)::timestamp,
    CASE
        WHEN rd.main_type = 'Routine'  THEN (random() * 100 + 40)::decimal(7,2)
        WHEN rd.main_type = 'Repair'   THEN (random() * 400 + 150)::decimal(7,2)
        WHEN rd.main_type = 'Bodywork' THEN (random() * 600 + 250)::decimal(7,2)
        WHEN rd.main_type = 'Cleaning' THEN (random() * 30 + 15)::decimal(7,2)
        ELSE 50.00
        END
FROM random_data rd
         CROSS JOIN LATERAL (
    SELECT vehicle_id, branch_id
    FROM Vehicle
    OFFSET rd.random_offset
        LIMIT 1
    ) v
         JOIN Branch b ON v.branch_id = b.branch_id
         CROSS JOIN LATERAL (
    SELECT mgr.manager_id
    FROM Manager mgr
             JOIN Employee e ON mgr.manager_id = e.employee_id
    WHERE e.branch_id = v.branch_id
    ORDER BY random()
    LIMIT 1
    ) m
         CROSS JOIN LATERAL (
    SELECT comp.company_id
    FROM Company comp
    WHERE comp.city = b.city
    ORDER BY random()
    LIMIT 1
    ) c;

-- 5 pati napravi run na querito
WITH Lookups AS (
    SELECT
        (SELECT array_agg(customer_id) FROM Customer) AS c_arr,
        (SELECT array_agg(discount_id) FROM Discount) AS d_arr,

        (SELECT array_agg(vehicle_id) FROM Vehicle) AS v_id_arr,
        (SELECT array_agg(branch_id) FROM Vehicle) AS v_branch_arr,
        (SELECT array_agg(model_id) FROM Vehicle) AS v_model_arr,

        (SELECT array_agg(branch_id) FROM Branch) AS b_arr,

        (SELECT count(*) FROM Customer) AS c_len,
        (SELECT count(*) FROM Discount) AS d_len,
        (SELECT count(*) FROM Vehicle) AS v_len,
        (SELECT count(*) FROM Branch) AS b_len
),

     BaseData AS (
         SELECT
             (1 + (random() * (c_len - 1))::int) AS c_idx,
             (1 + (random() * (v_len - 1))::int) AS v_idx,
             (1 + (random() * (b_len - 1))::int) AS b_idx,
             (1 + (random() * (d_len - 1))::int) AS d_idx,

             CURRENT_TIMESTAMP - ((random() * 400 - 20) * INTERVAL '1 day') AS b_date,
             (random() * 14 + 1) * INTERVAL '1 day' AS time_to_pickup,
             (random() * 10 + 2) * INTERVAL '1 day' AS rental_duration,

             random() AS r1,
             random() AS r2
         FROM Lookups
                  CROSS JOIN generate_series(1, 1000000) AS s(id)
     ),

     CalculatedRows AS (
         SELECT
             l.c_arr[c_idx] AS cid,

             l.v_branch_arr[v_idx] AS p_branch,

             CASE
                 WHEN r1 < 0.15 THEN l.b_arr[b_idx]
                 ELSE l.v_branch_arr[v_idx]
                 END AS r_branch,

             CASE
                 WHEN r1 < 0.10 THEN l.d_arr[d_idx]
                 ELSE NULL
                 END AS d_id,

             l.v_model_arr[v_idx] AS m_id,

             b_date,
             (b_date + time_to_pickup)::date AS p_date,
             (b_date + time_to_pickup + rental_duration)::date AS r_date,

             r2 AS cancel_roll
         FROM BaseData
                  CROSS JOIN Lookups l
     )

INSERT INTO RentalBooking (
    customer_id, pickup_branch_id, return_branch_id, discount, model_id,
    booking_date, pickup_date, return_date, booking_status, additional_fees
)
SELECT
    cid,
    p_branch,
    r_branch,
    d_id,
    m_id,
    b_date,
    p_date,
    r_date,

    CASE
        WHEN cancel_roll < 0.03 THEN 'Canceled'::status_booking
        WHEN r_date < CURRENT_DATE THEN 'Completed'::status_booking
        WHEN p_date <= CURRENT_DATE AND r_date >= CURRENT_DATE THEN 'Confirmed'::status_booking
        ELSE 'Reserved'::status_booking
        END,

    (random() * 25)::decimal(6,2)

FROM CalculatedRows;

-- vo total cost treba da presmetam dali ima discount ili nema
INSERT INTO RentalAgreement (
    agreement_id,
    vehicle_id,
    start_date,
    end_date,
    total_cost,
    status
)
SELECT DISTINCT ON (rb.booking_id)
    rb.booking_id,
    v.vehicle_id,
    rb.pickup_date,
    rb.return_date,
    ((rb.return_date - rb.pickup_date) * vm.daily_rate) + COALESCE(rb.additional_fees, 0) AS total,
    CASE
        WHEN rb.booking_status = 'Completed' THEN 'Closed'::status_agreement
        ELSE 'Active'::status_agreement
        END
FROM RentalBooking rb
         JOIN VehicleModel vm ON rb.model_id = vm.model_id
         JOIN Vehicle v ON v.model_id = rb.model_id AND v.branch_id = rb.pickup_branch_id
WHERE rb.booking_status IN ('Confirmed', 'Completed')
ORDER BY rb.booking_id, random();

-- TODO tipot na prekrsok treba da se smeni
INSERT INTO TrafficViolation (
    agreement_id,
    violation_type,
    violation_date,
    fine_amount,
    status
)
SELECT
    shuffled.agreement_id,

    (
        enum_range(NULL::type_violation)
        )[
        1 + (random() * (array_length(enum_range(NULL::type_violation), 1) - 1))::int
        ],

    shuffled.start_date + (random() * (shuffled.end_date - shuffled.start_date)) * interval '1 day',

    (random() * 250 + 45)::decimal(7,2),

    CASE
        WHEN shuffled.end_date < CURRENT_DATE - interval '30 days' THEN 'Resolved'::status_traffic_violation
        WHEN random() < 0.2 THEN 'Contested'::status_traffic_violation
        ELSE 'Pending'::status_traffic_violation
        END

FROM (
         SELECT agreement_id, start_date, end_date
         FROM RentalAgreement
         ORDER BY random()
     ) AS shuffled
WHERE random() < 0.03;

-- completed
INSERT INTO DamageReport (
    vehicle_id,
    agreement_id,
    employee_id,
    description,
    severity,
    repair_cost,
    report_date,
    status
)
SELECT
    shuffled.vehicle_id,
    shuffled.agreement_id,
    (SELECT e.employee_id
     FROM Employee e
              JOIN RentalBooking rb ON rb.booking_id = shuffled.agreement_id
     WHERE e.branch_id = rb.return_branch_id
       AND e.role = 'Inspector'
     ORDER BY random()
     LIMIT 1),
    (ARRAY['Scratched door', 'Broken mirror', 'Engine overheating', 'Tire blowout', 'Hail damage'])[1 + floor(random() * 5)],
    CASE
        WHEN sev_roll < 0.70 THEN 'Low'::severity_level
        WHEN sev_roll < 0.90 THEN 'Medium'::severity_level
        ELSE 'High'::severity_level
        END,
    CASE
        WHEN sev_roll < 0.70 THEN (random() * 150 + 50)::decimal(7,2)
        WHEN sev_roll < 0.90 THEN (random() * 600 + 200)::decimal(7,2)
        ELSE (random() * 5000 + 1000)::decimal(7,2)
        END,
    shuffled.end_date,
    CASE
        WHEN shuffled.end_date < CURRENT_DATE - interval '60 days' THEN 'Repaired'::status_damage_report
        WHEN sev_roll > 0.98 THEN 'Totaled'::status_damage_report
        ELSE 'UnderAssessment'::status_damage_report
        END
FROM (
         SELECT vehicle_id, agreement_id, end_date, random() AS sev_roll
         FROM RentalAgreement
         ORDER BY random()
     ) AS shuffled
WHERE random() < 0.015;

INSERT INTO Review (
    customer_id,
    agreement_id,
    rating,
    comment,
    review_date
)
SELECT
    rb.customer_id,
    ra.agreement_id,
    CASE
        WHEN dr.severity = 'High' THEN (random() * 1 + 1)::int
        WHEN tv.violation_id IS NOT NULL THEN (random() * 2 + 2)::int
        WHEN random() < 0.1 THEN 3
        ELSE (random() * 1 + 4)::int
        END AS final_rating,
    CASE
        WHEN dr.severity = 'High' THEN 'The car broke down and it was a disaster. Never again.'
        WHEN tv.violation_id IS NOT NULL THEN 'Car was fine but I got a fine. Check the rules!'
        WHEN random() < 0.2 THEN 'Great experience, very professional staff.'
        WHEN random() < 0.4 THEN 'Simple and fast. The car was clean.'
        ELSE 'Excellent service, will rent again from this branch!'
        END,
    ra.end_date + (random() * 6 + 1) * interval '1 day'
FROM RentalAgreement ra
         JOIN RentalBooking rb ON ra.agreement_id = rb.booking_id
         LEFT JOIN DamageReport dr ON ra.agreement_id = dr.agreement_id
         LEFT JOIN TrafficViolation tv ON ra.agreement_id = tv.agreement_id
WHERE ra.status = 'Closed'
  AND random() < 0.33
ORDER BY random();

WITH PenaltyAgg AS (
    SELECT agreement_id, SUM(fine_amount) AS total_fines
    FROM TrafficViolation
    GROUP BY agreement_id
),
     DamageAgg AS (
         SELECT agreement_id, SUM(repair_cost) AS total_repairs
         FROM DamageReport
         GROUP BY agreement_id
     )
INSERT INTO Invoice (
    agreement_id,
    invoice_date,
    due_date,
    base_amount,
    tax_amount,
    additional_fees,
    total_amount,
    is_paid
)
SELECT
    ra.agreement_id,
    ra.start_date,
    (ra.end_date + interval '15 days')::date,

    (CASE
         WHEN d.discount_type = 'Percentage' THEN (ra.total_cost * (1 - (d.value / 100)))
         WHEN d.discount_type = 'FlatAmount' THEN GREATEST(ra.total_cost - d.value, 0)
         ELSE ra.total_cost
        END)::decimal(7,2) AS base,

    ( (CASE
           WHEN d.discount_type = 'Percentage' THEN (ra.total_cost * (1 - (d.value / 100)))
           WHEN d.discount_type = 'FlatAmount' THEN GREATEST(ra.total_cost - d.value, 0)
           ELSE ra.total_cost
           END + COALESCE(rb.additional_fees, 0)) * 0.18 )::decimal(7,2) AS tax,

    ( COALESCE(rb.additional_fees, 0) +
      COALESCE(pa.total_fines, 0) +
      COALESCE(da.total_repairs, 0) )::decimal(7,2) AS total_fees,

    (
        (CASE
             WHEN d.discount_type = 'Percentage' THEN (ra.total_cost * (1 - (d.value / 100)))
             WHEN d.discount_type = 'FlatAmount' THEN GREATEST(ra.total_cost - d.value, 0)
             ELSE ra.total_cost
            END)
            +
        ( (CASE
               WHEN d.discount_type = 'Percentage' THEN (ra.total_cost * (1 - (d.value / 100)))
               WHEN d.discount_type = 'FlatAmount' THEN GREATEST(ra.total_cost - d.value, 0)
               ELSE ra.total_cost
               END + COALESCE(rb.additional_fees, 0)) * 0.18 )
            +
        ( COALESCE(rb.additional_fees, 0) + COALESCE(pa.total_fines, 0) + COALESCE(da.total_repairs, 0) )
        )::decimal(10,2) AS total,

    CASE
        WHEN ra.status = 'Closed' THEN true
        ELSE (random() < 0.50)
        END
FROM RentalAgreement ra
         JOIN RentalBooking rb ON ra.agreement_id = rb.booking_id
         LEFT JOIN Discount d ON rb.discount = d.discount_id
         LEFT JOIN PenaltyAgg pa ON ra.agreement_id = pa.agreement_id
         LEFT JOIN DamageAgg da ON ra.agreement_id = da.agreement_id;

-- treba da dodadam i za drugite enums sto se vo type_transaction
WITH enum_vals AS (
    SELECT enum_range(NULL::type_transaction) AS vals
)

INSERT INTO Transaction (
    invoice_id,
    transaction_date,
    description,
    transaction_type
)
SELECT
    i.invoice_id,

    i.invoice_date + (random() * 5 * interval '1 day'),

    CASE
        WHEN r < 0.70 THEN 'Automated rental payment via Gateway'
        WHEN r < 0.80 THEN 'Customer refund processed'
        WHEN r < 0.90 THEN 'Traffic violation fine charged'
        ELSE 'Security deposit recorded'
        END,

    CASE
        WHEN r < 0.70 THEN 'Payment'::type_transaction
        WHEN r < 0.80 THEN 'Refund'::type_transaction
        WHEN r < 0.90 THEN 'Fine'::type_transaction
        ELSE 'Deposit'::type_transaction
        END

FROM (
         SELECT *,
                random() AS r
         FROM Invoice
         WHERE is_paid = true
     ) i;

INSERT INTO Payment (
    payment_id,
    card_four_last,
    gateway_token,
    method,
    provider,
    is_active
)
SELECT
    transaction_id,
    lpad(floor(random() * 10000)::text, 4, '0'),
    md5(random()::text || transaction_id::text),
    (ARRAY['Credit Card', 'Debit Card'])[1 + floor(random() * 2)],
    (ARRAY['Visa', 'MasterCard', 'Halkbank', 'NLB', 'Stopanska'])[1 + floor(random() * 5)],
    false
FROM Transaction
WHERE transaction_type = 'Payment';

WITH params AS (
    SELECT NOW() AS now_val
),
     base AS (
         SELECT
             u.user_id,
             gen_random_uuid() AS session_id,
             p.now_val - (random() * interval '365 days') AS l_time,
             (random() * interval '4 hours' + interval '5 minutes') AS s_dur,

             -- single random per row
             random() AS r1,
             random() AS r2,

             -- fast IP generation (no string parsing to inet needed)
             (
                 (random()*250)::int || '.' ||
                 (random()*250)::int || '.' ||
                 (random()*250)::int || '.' ||
                 (random()*250)::int
                 )::inet AS ip

         FROM "user" u
                  CROSS JOIN generate_series(1, 20)
                  CROSS JOIN params p
     )
INSERT INTO UserSession (
    session_id,
    user_id,
    login_time,
    logout_time,
    last_active,
    ip_address,
    is_active
)
SELECT
    session_id,
    user_id,
    l_time,

    CASE
        WHEN r1 < 0.10 THEN NULL
        ELSE l_time + s_dur
        END,

    CASE
        WHEN r1 < 0.10 THEN l_time
        ELSE l_time + s_dur
        END,

    ip,

    (r1 < 0.10 AND l_time >= (SELECT now_val FROM params) - interval '1 day')

FROM base;

INSERT INTO VehicleTransfer (
    vehicle_id,
    agreement_id,
    authorized,
    from_branch_id,
    to_branch_id,
    transfer_date,
    status
)
SELECT
    ra.vehicle_id,
    ra.agreement_id,
    (SELECT e.employee_id
     FROM Employee e
     WHERE e.branch_id = rb.pickup_branch_id
     ORDER BY random()
     LIMIT 1) AS authorized,
    rb.pickup_branch_id,
    rb.return_branch_id,
    rb.return_date,
    'Completed'::status_vehicle_transfer
FROM RentalBooking rb
         JOIN RentalAgreement ra ON rb.booking_id = ra.agreement_id
WHERE rb.pickup_branch_id <> rb.return_branch_id
  AND rb.booking_status = 'Completed';

WITH
    insurance_companies AS (
        SELECT array_agg(company_id) AS arr
        FROM Company
        WHERE company_type = 'Insurance'
    ),
    managers AS (
        SELECT
            e.branch_id,
            array_agg(m.manager_id) AS arr
        FROM Manager m
                 JOIN Employee e ON m.manager_id = e.employee_id
        GROUP BY e.branch_id
    )

INSERT INTO InsurancePolicy (
    agreement_id,
    manager_id,
    company_id,
    policy_type,
    coverage_amount,
    start_date,
    end_date,
    is_premium,
    status
)
SELECT
    ra.agreement_id,

    mgr.arr[1 + (random() * (array_length(mgr.arr,1)-1))::int],

    comp.arr[1 + (random() * (array_length(comp.arr,1)-1))::int],

    (ARRAY['Basic','Collision','Comprehensive','Premium','Personal'])
        [1 + (random() * 4)::int]::type_policy,

    (random() * 5000 + 2000)::decimal(7,2),

    ra.start_date,
    ra.end_date,

    (random() < 0.20),

    CASE
        WHEN dr.agreement_id IS NOT NULL THEN 'Claimed'::status_policy
        WHEN random() < 0.01 THEN 'Void'::status_policy
        WHEN ra.end_date < NOW() THEN 'Expired'::status_policy
        ELSE 'Active'::status_policy
        END

FROM RentalAgreement ra

         LEFT JOIN DamageReport dr
                   ON dr.agreement_id = ra.agreement_id

         LEFT JOIN managers mgr
                   ON mgr.branch_id = (
                       SELECT rb.pickup_branch_id
                       FROM RentalBooking rb
                       WHERE rb.booking_id = ra.agreement_id
                       LIMIT 1
                   ),

     insurance_companies comp

WHERE random() < 0.65;

---------------------------------------------------------OLD-VIEWS------------------------------------------------------

CREATE VIEW v_available_vehicles_catalog AS
SELECT v.vehicle_id, m.make, m.name as model, m.body, m.transmission, m.fuel_type, m.daily_rate, b.city, v.color
FROM Vehicle v
         JOIN VehicleModel m ON v.model_id = m.model_id
         JOIN Branch b ON v.branch_id = b.branch_id
WHERE v.status = 'Available';

CREATE VIEW v_customer_active_rentals AS
SELECT u.user_id,
       u.first_name,
       u.last_name,
       v.license_plate,
       m.make,
       m.name as model,
       ra.start_date,
       ra.end_date,
       b.city as return_location
FROM RentalAgreement ra
         JOIN RentalBooking rb ON ra.agreement_id = rb.booking_id
         JOIN "user" u ON rb.customer_id = (SELECT customer_id FROM Customer WHERE user_id = u.user_id)
         JOIN Vehicle v ON ra.vehicle_id = v.vehicle_id
         JOIN VehicleModel m ON v.model_id = m.model_id
         JOIN Branch b ON rb.return_branch_id = b.branch_id
WHERE ra.status = 'Active';

CREATE VIEW v_customer_billing_history AS
SELECT i.agreement_id, i.invoice_date, i.total_amount, i.is_paid, ra.status as agreement_status
FROM Invoice i
         JOIN RentalAgreement ra ON i.agreement_id = ra.agreement_id
         JOIN RentalBooking rb ON ra.agreement_id = rb.booking_id
         LEFT JOIN Discount d ON rb.discount = d.discount_id;

CREATE VIEW v_fleet_health_report AS
SELECT v.vehicle_id, v.license_plate, v.status, COUNT(dr.damage_id) as total_damages, SUM(dr.repair_cost) as total_repair_costs
FROM Vehicle v
         LEFT JOIN DamageReport dr ON v.vehicle_id = dr.vehicle_id
GROUP BY v.vehicle_id, v.license_plate, v.status;

CREATE VIEW v_insurance_claims_overview AS
SELECT ip.policy_id, c.name as insurance_company, dr.repair_cost, ip.coverage_amount,
       (ip.coverage_amount - dr.repair_cost) as remaining_coverage
FROM InsurancePolicy ip
         JOIN Company c ON ip.company_id = c.company_id
         JOIN DamageReport dr ON ip.agreement_id = dr.agreement_id
WHERE ip.status = 'Claimed';

CREATE VIEW v_branch_revenue_performance AS
SELECT b.city, COUNT(rb.booking_id) as total_bookings, SUM(i.total_amount) as total_revenue
FROM Branch b
         JOIN RentalBooking rb ON b.branch_id = rb.pickup_branch_id
         JOIN Invoice i ON rb.booking_id = i.agreement_id
GROUP BY b.city
ORDER BY total_revenue DESC;

CREATE VIEW v_popular_vehicle_models AS
SELECT m.make, m.name, COUNT(rb.booking_id) as rent_count
FROM VehicleModel m
         JOIN RentalBooking rb ON m.model_id = rb.model_id
GROUP BY m.make, m.name
ORDER BY rent_count DESC;

CREATE VIEW v_high_risk_customers AS
SELECT u.first_name, u.last_name, COUNT(tv.violation_id) as violations, COUNT(dr.damage_id) as damages
FROM "user" u
         JOIN Customer c ON u.user_id = c.user_id
         JOIN RentalBooking rb ON c.customer_id = rb.customer_id
         LEFT JOIN TrafficViolation tv ON rb.booking_id = tv.agreement_id
         LEFT JOIN DamageReport dr ON rb.booking_id = dr.agreement_id
GROUP BY u.user_id, u.first_name, u.last_name
HAVING COUNT(tv.violation_id) > 2 OR COUNT(dr.damage_id) > 1;

-----------------------------------------------------------VIEWS--------------------------------------------------------

-- Available Vehicles
-- 600ms
CREATE VIEW v_available_vehicles_catalog AS
SELECT v.vehicle_id, m.make, m.name as model, m.body, m.transmission, m.fuel_type, m.daily_rate, b.city, v.color
FROM Vehicle v
         JOIN VehicleModel m ON v.model_id = m.model_id
         JOIN Branch b ON v.branch_id = b.branch_id
WHERE v.status = 'Available';

-- Customer billing history
-- 600ms
CREATE VIEW v_customer_billing_history AS
SELECT
    rb.customer_id,
    i.agreement_id,
    i.invoice_date,
    i.total_amount,
    i.is_paid,
    ra.status as agreement_status
FROM Invoice i
         JOIN RentalAgreement ra ON i.agreement_id = ra.agreement_id
         JOIN RentalBooking rb ON ra.agreement_id = rb.booking_id;

-- Active Rentals
-- 9seconds
CREATE VIEW v_customer_active_rentals AS
SELECT
    u.user_id,
    u.first_name,
    u.last_name,
    v.license_plate,
    m.make,
    m.name as model,
    ra.start_date,
    ra.end_date,
    b.city as return_location
FROM RentalAgreement ra
         JOIN RentalBooking rb ON ra.agreement_id = rb.booking_id
         JOIN Customer c ON rb.customer_id = c.customer_id
         JOIN "user" u ON c.user_id = u.user_id
         JOIN Vehicle v ON ra.vehicle_id = v.vehicle_id
         JOIN VehicleModel m ON v.model_id = m.model_id
         JOIN Branch b ON rb.return_branch_id = b.branch_id
WHERE ra.status = 'Active'
  AND v.status = 'Rented';

-- Pregled na vozilata
-- 600ms
CREATE VIEW v_fleet_health_report AS
SELECT v.vehicle_id, v.license_plate, v.status, COUNT(dr.damage_id) as total_damages, SUM(dr.repair_cost) as total_repair_costs
FROM Vehicle v
         LEFT JOIN DamageReport dr ON v.vehicle_id = dr.vehicle_id
GROUP BY v.vehicle_id, v.license_plate, v.status;

-- Claimed Policy
-- 600ms
CREATE VIEW v_insurance_claims_overview AS
SELECT ip.policy_id, c.name as insurance_company, dr.repair_cost, ip.coverage_amount,
       (ip.coverage_amount - dr.repair_cost) as remaining_coverage
FROM InsurancePolicy ip
         JOIN Company c ON ip.company_id = c.company_id
         JOIN DamageReport dr ON ip.agreement_id = dr.agreement_id
WHERE ip.status = 'Claimed';

-- Revenue za site gradovi
-- 9 sekundi execution. Kje treba indeks
CREATE MATERIALIZED VIEW v_branch_revenue_performance AS
WITH BranchStats AS (
    SELECT
        rb.pickup_branch_id,
        COUNT(rb.booking_id) as total_bookings,
        SUM(i.total_amount) as total_revenue
    FROM RentalBooking rb
             JOIN Invoice i ON rb.booking_id = i.agreement_id
    GROUP BY rb.pickup_branch_id
)
SELECT
    b.city,
    COALESCE(bs.total_bookings, 0) as total_bookings,
    COALESCE(bs.total_revenue, 0) as total_revenue
FROM Branch b
         LEFT JOIN BranchStats bs ON b.branch_id = bs.pickup_branch_id
ORDER BY total_revenue DESC NULLS LAST;

-- Najpopularni modeli na vozila
-- 2 seconds
-- CREATE VIEW v_popular_vehicle_models AS
-- WITH ModelCounts AS (
--     SELECT model_id, COUNT(*) as rent_count
--     FROM RentalBooking
--     GROUP BY model_id
-- )
-- SELECT
--     m.make,
--     m.name,
--     COALESCE(mc.rent_count, 0) as rent_count
-- FROM VehicleModel m
--          LEFT JOIN ModelCounts mc ON m.model_id = mc.model_id
-- ORDER BY rent_count DESC;

-- Korisnici sto imaat napraveno prekrsok
-- 1.5 seconds
-- CREATE VIEW v_high_risk_customers AS
-- WITH ViolationCounts AS (
--     SELECT agreement_id, COUNT(*) as violation_count
--     FROM TrafficViolation
--     GROUP BY agreement_id
-- ),
--      DamageCounts AS (
--          SELECT agreement_id, COUNT(*) as damage_count
--          FROM DamageReport
--          GROUP BY agreement_id
--      )
-- SELECT
--     u.first_name,
--     u.last_name,
--     COALESCE(vc.violation_count, 0) as violations,
--     COALESCE(dc.damage_count, 0) as damages
-- FROM "user" u
--          JOIN Customer c ON u.user_id = c.user_id
--          JOIN RentalBooking rb ON c.customer_id = rb.customer_id
--          LEFT JOIN ViolationCounts vc ON rb.booking_id = vc.agreement_id
--          LEFT JOIN DamageCounts dc ON rb.booking_id = dc.agreement_id
-- WHERE vc.violation_count > 0 OR dc.damage_count > 0;

CREATE OR REPLACE VIEW v_high_risk_customers AS
SELECT
    u.first_name,
    u.last_name,
    SUM(COALESCE(vc.violation_count, 0)) AS violations,
    SUM(COALESCE(dc.damage_count, 0))    AS damages
FROM "user" u
         JOIN Customer c         ON u.user_id       = c.user_id
         JOIN RentalBooking rb   ON c.customer_id   = rb.customer_id
         LEFT JOIN (
    SELECT agreement_id, COUNT(*) AS violation_count
    FROM TrafficViolation GROUP BY agreement_id
) vc ON rb.booking_id = vc.agreement_id
         LEFT JOIN (
    SELECT agreement_id, COUNT(*) AS damage_count
    FROM DamageReport GROUP BY agreement_id
) dc ON rb.booking_id = dc.agreement_id
GROUP BY u.user_id, u.first_name, u.last_name
HAVING SUM(COALESCE(vc.violation_count, 0)) > 0
    OR SUM(COALESCE(dc.damage_count, 0))    > 0;

-- 3 seconds
CREATE VIEW v_maintenance_priority_list AS
WITH LastServicePerVehicle AS (
    SELECT
        vehicle_id,
        MAX(service_date) as last_service_date
    FROM MaintenanceRecord
    GROUP BY vehicle_id
)
SELECT
    v.vehicle_id,
    v.license_plate,
    ls.last_service_date AS last_service,
    COUNT(ra.agreement_id) AS rentals_since_service
FROM Vehicle v
         LEFT JOIN LastServicePerVehicle ls ON v.vehicle_id = ls.vehicle_id
         LEFT JOIN RentalAgreement ra ON v.vehicle_id = ra.vehicle_id
    AND (ra.start_date > ls.last_service_date OR ls.last_service_date IS NULL)
WHERE v.status != 'Maintenance'
GROUP BY v.vehicle_id, v.license_plate, ls.last_service_date
ORDER BY rentals_since_service DESC;

-- 600ms
CREATE VIEW v_vehicle_availability_stats AS
SELECT
    status,
    COUNT(*) as vehicle_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) as percentage
FROM Vehicle
GROUP BY status;

CREATE VIEW v_unpaid_invoices_contact_list AS
SELECT
    i.invoice_id,
    u.first_name || ' ' || u.last_name AS customer_name,
    u.email,
    u.phone,
    i.total_amount,
    i.due_date,
    ra.status AS agreement_status,
    i.is_paid
FROM Invoice i
         JOIN RentalAgreement ra ON i.agreement_id = ra.agreement_id
         JOIN RentalBooking rb ON ra.agreement_id = rb.booking_id
         JOIN Customer c ON rb.customer_id = c.customer_id
         JOIN "user" u ON c.user_id = u.user_id
WHERE i.is_paid = false AND i.due_date <= CURRENT_DATE;

CREATE VIEW v_vehicle_damage_history AS
SELECT
    v.vehicle_id,
    v.license_plate,
    m.make || ' ' || m.name AS model_name,
    dr.description AS damage_description,
    dr.severity,
    dr.repair_cost,
    dr.report_date,
    u.first_name || ' ' || u.last_name AS reporting_employee
FROM DamageReport dr
JOIN Vehicle v ON dr.vehicle_id = v.vehicle_id
JOIN VehicleModel m ON v.model_id = m.model_id
LEFT JOIN Employee e ON dr.employee_id = e.employee_id
LEFT JOIN "user" u ON e.user_id = u.user_id;

CREATE VIEW v_active_security_sessions AS
SELECT
    s.session_id,
    u.email,
    u.first_name || ' ' || u.last_name AS full_name,
    s.login_time,
    s.ip_address,
    s.last_active
FROM UserSession s
         JOIN "user" u ON s.user_id = u.user_id
WHERE s.is_active = true AND s.logout_time IS NULL;

CREATE INDEX idx_ra_agreement ON RentalAgreement(agreement_id);
CREATE INDEX idx_invoice_agreement ON Invoice(agreement_id);
CREATE INDEX idx_violation_agreement ON TrafficViolation(agreement_id);
CREATE INDEX idx_ra_status ON RentalAgreement(status);
CREATE INDEX idx_booking_id ON RentalBooking(booking_id);
CREATE INDEX idx_v_status ON Vehicle(status);
CREATE INDEX idx_invoice_unpaid_due ON Invoice (is_paid, due_date)
    WHERE is_paid = false;
CREATE INDEX idx_active_sessions_partial
    ON UserSession (user_id, login_time, ip_address)
    WHERE is_active = true AND logout_time IS NULL;


CREATE INDEX idx_rb_model_id ON RentalBooking (model_id);
CREATE INDEX idx_ip_company_id ON InsurancePolicy (company_id);
CREATE INDEX idx_usersession_user_active ON UserSession (user_id, is_active);
CREATE INDEX idx_rentalagreement_vehicle_id ON RentalAgreement (vehicle_id);
ANALYZE UserSession;
ANALYZE RentalAgreement;

BEGIN;
EXPLAIN ANALYZE
INSERT INTO RentalBooking (
    customer_id, pickup_branch_id, return_branch_id, model_id,
    booking_date, pickup_date, return_date, booking_status, additional_fees
) VALUES (
             1303631, 1, 1, 1,
             NOW(), CURRENT_DATE, CURRENT_DATE + INTERVAL '3 days',
             'Confirmed', 0.00
         );
ROLLBACK;

BEGIN;
EXPLAIN ANALYZE
UPDATE RentalBooking
SET additional_fees = 15.50
WHERE booking_id = (SELECT booking_id FROM RentalBooking LIMIT 1);
ROLLBACK;

BEGIN;
EXPLAIN ANALYZE
UPDATE RentalBooking
SET booking_status = 'Canceled'
WHERE model_id = (SELECT model_id FROM VehicleModel LIMIT 1);
ROLLBACK;

BEGIN;
EXPLAIN ANALYZE
INSERT INTO InsurancePolicy (
    agreement_id, company_id, policy_type, coverage_amount,
    start_date, end_date, is_premium, status
) VALUES (
             5949797,
             1,
             'Basic', 5000.00,
             NOW(), NOW() + INTERVAL '7 days',
             true, 'Active'
         );
ROLLBACK;

BEGIN;
EXPLAIN ANALYZE
UPDATE InsurancePolicy
SET status = 'Expired'
WHERE company_id = (SELECT company_id FROM Company LIMIT 1);
ROLLBACK;

BEGIN;
EXPLAIN ANALYZE
INSERT INTO UserSession (
    session_id, user_id, login_time, ip_address, is_active
) VALUES (
             gen_random_uuid(),
             (SELECT user_id FROM "user" LIMIT 1),
             NOW(),
             '192.168.1.1',
             true
         );
ROLLBACK;

BEGIN;
EXPLAIN ANALYZE
UPDATE UserSession
SET logout_time = NOW(), is_active = false
WHERE user_id = (SELECT user_id FROM "user" LIMIT 1)
  AND is_active = true;
ROLLBACK;


BEGIN;
EXPLAIN ANALYZE
UPDATE RentalAgreement
SET total_cost = total_cost * 1.10
WHERE vehicle_id = (SELECT vehicle_id FROM Vehicle LIMIT 1);
ROLLBACK;

--------------------------------------TRIGGERS--------------------------------------------------------------------------

-- Nedostapni vozila
CREATE OR REPLACE FUNCTION fn_prevent_unavailable_rental()
    RETURNS TRIGGER AS $$
DECLARE
    v_status status_vehicle;
BEGIN
    IF TG_OP = 'UPDATE' AND OLD.vehicle_id = NEW.vehicle_id THEN
        RETURN NEW;
    END IF;

    SELECT status INTO v_status FROM Vehicle WHERE vehicle_id = NEW.vehicle_id;

    IF v_status != 'Available' THEN
        RAISE EXCEPTION 'Error: Vehicle with ID % is not available. Current status: %',
            NEW.vehicle_id, v_status;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_before_rental_agreement_insert
    BEFORE INSERT OR UPDATE ON RentalAgreement
    FOR EACH ROW
EXECUTE FUNCTION fn_prevent_unavailable_rental();

-- Number of vehicles from a specific model in the branch
CREATE OR REPLACE FUNCTION fn_get_available_vehicles_count(
    p_model_id bigint,
    p_branch_id bigint
)
    RETURNS integer AS $$
DECLARE
    v_count integer;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM Vehicle
    WHERE model_id = p_model_id
      AND branch_id = p_branch_id
      AND status = 'Available';

    RETURN v_count;
END;
$$ LANGUAGE plpgsql;

-- Transfer vehicle
CREATE OR REPLACE PROCEDURE pr_execute_vehicle_transfer(
    p_vehicle_id bigint,
    p_from_branch bigint,
    p_to_branch bigint,
    p_employee_id bigint
)
AS $$
BEGIN
    INSERT INTO VehicleTransfer (vehicle_id, authorized, from_branch_id, to_branch_id, transfer_date, status)
    VALUES (p_vehicle_id, p_employee_id, p_from_branch, p_to_branch, CURRENT_DATE, 'Completed');

    UPDATE Vehicle
    SET branch_id = p_to_branch,
        status = 'Available'
    WHERE vehicle_id = p_vehicle_id;

END;
$$ LANGUAGE plpgsql;

-- Generate invoice after agreement
CREATE OR REPLACE FUNCTION fn_auto_generate_invoice()
    RETURNS TRIGGER AS $$
DECLARE
    v_discount_type type_discount;
    v_discount_value integer;
    v_rb_additional_fees decimal(6,2);
    v_discounted_cost decimal(10,2);
    v_base decimal(10,2);
    v_tax decimal(10,2);
    v_additional_fees decimal(10,2);
BEGIN
    SELECT d.discount_type, d.value, rb.additional_fees
    INTO v_discount_type, v_discount_value, v_rb_additional_fees
    FROM RentalBooking rb LEFT JOIN Discount d ON rb.discount = d.discount_id
    WHERE rb.booking_id = NEW.agreement_id;

    v_discounted_cost := CASE
         WHEN v_discount_type = 'Percentage' THEN NEW.total_cost * (1 - v_discount_value::decimal / 100)
         WHEN v_discount_type = 'FlatAmount' THEN GREATEST(NEW.total_cost - v_discount_value, 0)
         ELSE NEW.total_cost
    END;

    v_additional_fees := COALESCE(v_rb_additional_fees, 0);
    v_tax := ROUND(((v_discounted_cost + v_additional_fees) * 0.18)::numeric, 2);
    v_base := ROUND(v_discounted_cost::numeric, 2);

    INSERT INTO Invoice (agreement_id, invoice_date, due_date, base_amount, tax_amount, additional_fees, total_amount, is_paid)
    VALUES (
               NEW.agreement_id,
               CURRENT_TIMESTAMP,
               (CURRENT_DATE + INTERVAL '7 days')::date,
               v_base,
               v_tax,
               v_additional_fees,
               v_base + v_tax + v_additional_fees,
               false
           );

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_after_rental_agreement_invoice
    AFTER INSERT ON RentalAgreement
    FOR EACH ROW
EXECUTE FUNCTION fn_auto_generate_invoice();

-- Damage report and status change
CREATE OR REPLACE PROCEDURE pr_register_damage_report(
    p_vehicle_id bigint,
    p_agreement_id bigint,
    p_employee_id bigint,
    p_description varchar,
    p_severity severity_level,
    p_cost decimal(7,2)
)
AS $$
BEGIN
    INSERT INTO DamageReport (vehicle_id, agreement_id, employee_id, description, severity, repair_cost, report_date, status)
    VALUES (p_vehicle_id, p_agreement_id, p_employee_id, p_description, p_severity, p_cost, NOW(), 'Reported');

    UPDATE Vehicle
    SET status = CASE WHEN p_severity = 'High' THEN 'OutOfService'::status_vehicle ELSE 'Maintenance'::status_vehicle END
    WHERE vehicle_id = p_vehicle_id;

    IF p_severity = 'High' THEN
        UPDATE InsurancePolicy SET status = 'Claimed' WHERE agreement_id = p_agreement_id;
    END IF;

END;
$$ LANGUAGE plpgsql;

-- Detect late agreements
CREATE OR REPLACE PROCEDURE pr_check_and_set_overdue_agreements()
AS $$
DECLARE
    v_updated_rows integer;
BEGIN
    UPDATE RentalAgreement
    SET status = 'Overdue'
    WHERE status = 'Active'
      AND end_date < CURRENT_DATE;

    GET DIAGNOSTICS v_updated_rows = ROW_COUNT;
    RAISE NOTICE 'The system successfully detected and updated % late agreements.', v_updated_rows;

END;
$$ LANGUAGE plpgsql;

-- Traffic violation and invoice charged
CREATE OR REPLACE FUNCTION fn_charge_violation_to_invoice()
    RETURNS TRIGGER AS $$
BEGIN
    UPDATE Invoice
    SET additional_fees = COALESCE(additional_fees, 0) + NEW.fine_amount,
        total_amount = total_amount + NEW.fine_amount
    WHERE agreement_id = NEW.agreement_id;

    NEW.status := 'ChargedToCustomer'::status_traffic_violation;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_before_traffic_violation_insert
    BEFORE INSERT ON TrafficViolation
    FOR EACH ROW
EXECUTE FUNCTION fn_charge_violation_to_invoice();

-- Vehicle Maintenance
CREATE OR REPLACE PROCEDURE pr_complete_vehicle_maintenance(
    p_vehicle_id bigint,
    p_manager_id bigint,
    p_company_id bigint,
    p_type type_maintenance,
    p_cost decimal(7,2)
)
AS $$
BEGIN
    INSERT INTO MaintenanceRecord (vehicle_id, manager_id, company_id, maintenance_type, service_date, cost)
    VALUES (p_vehicle_id, p_manager_id, p_company_id, p_type, CURRENT_TIMESTAMP, p_cost);

    UPDATE Vehicle
    SET status = 'Available'::status_vehicle
    WHERE vehicle_id = p_vehicle_id;

END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE PROCEDURE pr_create_rental_booking(
    p_customer_id bigint,
    p_pickup_branch_id bigint,
    p_return_branch_id bigint,
    p_model_id bigint,
    p_pickup_date date,
    p_return_date date,
    p_discount_code char(8) DEFAULT NULL,
    p_additional_fees decimal(6,2) DEFAULT 0.00,
    INOUT p_booking_id bigint DEFAULT NULL,
    INOUT p_agreement_id bigint DEFAULT NULL
)
AS $$
DECLARE
    v_license_expiry date;
    v_discount_id bigint;
    v_discount_type type_discount;
    v_discount_value integer;
    v_daily_rate decimal(7,2);
    v_vehicle_id bigint;
    v_total_cost decimal(10,2);
BEGIN

    -- ── 1. CUSTOMER ─────────────────────────────────────────────────────────
    SELECT driver_license_expiry
    INTO v_license_expiry
    FROM Customer
    WHERE customer_id = p_customer_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Customer with ID % does not exist', p_customer_id;
    END IF;

    IF v_license_expiry < p_pickup_date THEN
        RAISE EXCEPTION 'Customer % driver license expires on %, before pickup date %',
            p_customer_id, v_license_expiry, p_pickup_date;
    END IF;

    -- ── 2. DATES ────────────────────────────────────────────────────────────
    IF p_pickup_date < CURRENT_DATE THEN
        RAISE EXCEPTION 'Pickup date % cannot be in the past', p_pickup_date;
    END IF;

    IF p_return_date < p_pickup_date THEN
        RAISE EXCEPTION 'Return date % must be on or after pickup date %',
            p_return_date, p_pickup_date;
    END IF;

    -- ── 3. BRANCHES ─────────────────────────────────────────────────────────
    IF NOT EXISTS (SELECT 1 FROM Branch WHERE branch_id = p_pickup_branch_id) THEN
        RAISE EXCEPTION 'Pickup branch % does not exist', p_pickup_branch_id;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM Branch WHERE branch_id = p_return_branch_id) THEN
        RAISE EXCEPTION 'Return branch % does not exist', p_return_branch_id;
    END IF;

    -- ── 4. MODEL ────────────────────────────────────────────────────────────
    SELECT daily_rate
    INTO v_daily_rate
    FROM VehicleModel
    WHERE model_id = p_model_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Vehicle model % does not exist', p_model_id;
    END IF;

    -- ── 5. DISCOUNT ─────────────────────────────────────────────────────────
    IF p_discount_code IS NOT NULL THEN
        SELECT discount_id, discount_type, value
        INTO v_discount_id, v_discount_type, v_discount_value
        FROM Discount
        WHERE code = p_discount_code
        AND expiry_date >= CURRENT_DATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Discount code % is invalid or has expired',
                p_discount_code;
        END IF;
    END IF;

    -- ── 6. CREATE BOOKING ───────────────────────────────────────────────────
    INSERT INTO RentalBooking (
        customer_id,
        pickup_branch_id,
        return_branch_id,
        discount,
        model_id,
        booking_date,
        pickup_date,
        return_date,
        booking_status,
        additional_fees
    )
    VALUES (
       p_customer_id,
       p_pickup_branch_id,
       p_return_branch_id,
       v_discount_id,
       p_model_id,
       CURRENT_TIMESTAMP,
       p_pickup_date,
       p_return_date,
       'Reserved',
       p_additional_fees
    )
    RETURNING booking_id INTO p_booking_id;

    -- ── 7. FIND AVAILABLE VEHICLE ───────────────────────────────────────────
    -- FOR UPDATE SKIP LOCKED is critical here.
    -- Without it, two concurrent bookings for the same model
    -- could both read the same vehicle as Available and both
    -- try to assign it, causing a race condition.
    -- SKIP LOCKED makes the second caller skip that row
    -- and either pick a different vehicle or fall through to Reserved.
    SELECT vehicle_id
    INTO v_vehicle_id
    FROM Vehicle
    WHERE model_id = p_model_id
    AND branch_id = p_pickup_branch_id
    AND status = 'Available'
    ORDER BY random()
    LIMIT 1 FOR UPDATE SKIP LOCKED;

    -- ── 8A. VEHICLE FOUND — CONFIRM IMMEDIATELY ─────────────────────────────
    IF v_vehicle_id IS NOT NULL THEN
        v_total_cost := (p_return_date - p_pickup_date) * v_daily_rate
            + COALESCE(p_additional_fees, 0);

        -- Apply discount to the total cost
        IF v_discount_type = 'Percentage' THEN
            v_total_cost := v_total_cost * (1 - v_discount_value::decimal / 100);
        ELSIF v_discount_type = 'FlatAmount' THEN
            v_total_cost := GREATEST(v_total_cost - v_discount_value, 0);
        END IF;

        -- This INSERT fires two triggers automatically:
        --   fn_prevent_unavailable_rental  → verifies vehicle is still Available
        --   fn_auto_generate_invoice       → creates the Invoice row
        INSERT INTO RentalAgreement (
            agreement_id,
            vehicle_id,
            start_date,
            end_date,
            total_cost,
            status
        )
        VALUES (
           p_booking_id,
           v_vehicle_id,
           p_pickup_date,
           p_return_date,
           ROUND(v_total_cost::numeric, 2),
           'Active'
        );

        p_agreement_id := p_booking_id;

        UPDATE RentalBooking
        SET booking_status = 'Confirmed'
        WHERE booking_id = p_booking_id;

        RAISE NOTICE
        'Booking % confirmed. Vehicle % assigned. Agreement % created. Total cost: %',
        p_booking_id, v_vehicle_id, p_agreement_id,
        ROUND(v_total_cost::numeric, 2);

        -- ── 8B. NO VEHICLE — STAY RESERVED ──────────────────────────────────────
    ELSE
        RAISE NOTICE
            'Booking % created as Reserved. No vehicle currently available for model % at branch %.',
            p_booking_id, p_model_id, p_pickup_branch_id;
    END IF;

END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE PROCEDURE pr_confirm_reserved_booking(p_booking_id bigint, INOUT p_vehicle_id bigint DEFAULT NULL)
AS $$
DECLARE
    v_status status_booking;
    v_pickup_branch_id bigint;
    v_return_branch_id bigint;
    v_model_id bigint;
    v_pickup_date date;
    v_return_date date;
    v_daily_rate decimal(7,2);
    v_discount_id bigint;
    v_discount_type type_discount;
    v_discount_value integer;
    v_additional_fees decimal(6,2);
    v_total_cost decimal(10,2);
BEGIN
    -- Pull everything needed from the existing booking
    SELECT rb.booking_status,
           rb.pickup_branch_id,
           rb.return_branch_id,
           rb.model_id,
           rb.pickup_date,
           rb.return_date,
           rb.discount,
           rb.additional_fees,
           vm.daily_rate,
           d.discount_type,
           d.value
    INTO v_status,
        v_pickup_branch_id,
        v_return_branch_id,
        v_model_id,
        v_pickup_date,
        v_return_date,
        v_discount_id,
        v_additional_fees,
        v_daily_rate,
        v_discount_type,
        v_discount_value
    FROM RentalBooking rb
    JOIN VehicleModel vm ON rb.model_id = vm.model_id
    LEFT JOIN Discount d ON rb.discount = d.discount_id
    WHERE rb.booking_id = p_booking_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking % does not exist', p_booking_id;
    END IF;

    IF v_status != 'Reserved' THEN
        RAISE EXCEPTION 'Booking % cannot be confirmed — current status is %', p_booking_id, v_status;
    END IF;

    IF v_pickup_date < CURRENT_DATE THEN
        RAISE EXCEPTION
            'Booking % pickup date % has already passed. Cancel or reschedule instead.', p_booking_id, v_pickup_date;
    END IF;

    SELECT vehicle_id
    INTO p_vehicle_id
    FROM Vehicle
    WHERE model_id = v_model_id
    AND branch_id = v_pickup_branch_id
    AND status = 'Available'
    ORDER BY random()
    LIMIT 1 FOR UPDATE SKIP LOCKED;

    IF p_vehicle_id IS NULL THEN
        RAISE NOTICE 'No vehicle available yet for booking %. Still Reserved.',
            p_booking_id;
        RETURN;
    END IF;

    v_total_cost := (v_return_date - v_pickup_date) * v_daily_rate + COALESCE(v_additional_fees, 0);

    IF v_discount_type = 'Percentage' THEN
        v_total_cost := v_total_cost * (1 - v_discount_value::decimal / 100);
    ELSIF v_discount_type = 'FlatAmount' THEN
        v_total_cost := GREATEST(v_total_cost - v_discount_value, 0);
    END IF;

    INSERT INTO RentalAgreement (agreement_id, vehicle_id, start_date, end_date, total_cost, status)
    VALUES (
   p_booking_id,
   p_vehicle_id,
   v_pickup_date,
   v_return_date,
   ROUND(v_total_cost::numeric, 2),
   'Active'
    );

    UPDATE RentalBooking
    SET booking_status = 'Confirmed'
    WHERE booking_id = p_booking_id;

    RAISE NOTICE 'Reserved booking % confirmed. Vehicle % assigned.', p_booking_id, p_vehicle_id;

END;
$$ LANGUAGE plpgsql;

-- Successfully returned vehicle and closed agreement
CREATE OR REPLACE PROCEDURE pr_finalize_rental_return(p_agreement_id bigint)
AS $$
DECLARE
    v_vehicle_id bigint;
    v_model_id bigint;
    v_branch_id bigint;
    v_next_booking_id bigint;
    v_dummy_vehicle bigint;
BEGIN
    SELECT ra.vehicle_id, v.model_id, rb.return_branch_id
    INTO v_vehicle_id, v_model_id, v_branch_id
    FROM RentalAgreement ra
    JOIN RentalBooking rb ON ra.agreement_id = rb.booking_id
    JOIN Vehicle v ON ra.vehicle_id = v.vehicle_id
    WHERE ra.agreement_id = p_agreement_id;

    UPDATE RentalAgreement
    SET status = 'Closed'
    WHERE agreement_id = p_agreement_id;

    UPDATE RentalBooking
    SET booking_status = 'Completed'
    WHERE booking_id = p_agreement_id;

    -- Check if any Reserved booking is waiting for this model at this branch
    SELECT booking_id
    INTO v_next_booking_id
    FROM RentalBooking
    WHERE model_id = v_model_id
    AND pickup_branch_id = v_branch_id
    AND booking_status = 'Reserved'
    AND pickup_date >= CURRENT_DATE
    ORDER BY booking_date
    LIMIT 1;

    IF v_next_booking_id IS NOT NULL THEN
        CALL pr_confirm_reserved_booking(
            p_booking_id => v_next_booking_id,
            p_vehicle_id => v_dummy_vehicle
        );
    END IF;

END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION fn_set_vehicle_rented_on_agreement()
    RETURNS TRIGGER AS $$
BEGIN
    IF NEW.vehicle_id IS NOT NULL THEN
        UPDATE Vehicle
        SET status = 'Rented'
        WHERE vehicle_id = NEW.vehicle_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_after_agreement_insert_set_rented
    AFTER INSERT ON RentalAgreement
    FOR EACH ROW
EXECUTE FUNCTION fn_set_vehicle_rented_on_agreement();

CREATE OR REPLACE FUNCTION fn_sync_vehicle_on_agreement_change()
    RETURNS TRIGGER AS $$
BEGIN
    IF OLD.status = NEW.status OR NEW.vehicle_id IS NULL THEN
        RETURN NEW;
    END IF;

    IF NEW.status IN ('Closed', 'Terminated') THEN
        UPDATE Vehicle
        SET status = CASE
            WHEN status IN ('Maintenance'::status_vehicle, 'OutOfService'::status_vehicle)
            THEN status
            ELSE 'Available'::status_vehicle
        END
        WHERE  vehicle_id = NEW.vehicle_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_after_agreement_status_change
    AFTER UPDATE ON RentalAgreement
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
EXECUTE FUNCTION fn_sync_vehicle_on_agreement_change();

CREATE OR REPLACE FUNCTION fn_charge_damage_to_invoice()
    RETURNS TRIGGER AS $$
BEGIN
    IF NEW.repair_cost IS NOT NULL AND NEW.repair_cost > 0 THEN
        UPDATE Invoice
        SET additional_fees = COALESCE(additional_fees, 0) + NEW.repair_cost, total_amount = total_amount + NEW.repair_cost
        WHERE agreement_id = NEW.agreement_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_after_damage_report_insert
    AFTER INSERT ON DamageReport
    FOR EACH ROW
EXECUTE FUNCTION fn_charge_damage_to_invoice();

CREATE OR REPLACE FUNCTION fn_validate_review_eligibility()
    RETURNS TRIGGER AS $$
DECLARE
    v_status status_agreement;
BEGIN
    SELECT status INTO v_status
    FROM RentalAgreement
    WHERE agreement_id = NEW.agreement_id;

    IF v_status != 'Closed' THEN
        RAISE EXCEPTION
            'Cannot submit review for agreement % — rental must be completed first (current status: %)',
            NEW.agreement_id, v_status;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_before_review_validate
    BEFORE INSERT ON Review
    FOR EACH ROW
EXECUTE FUNCTION fn_validate_review_eligibility();

CREATE OR REPLACE PROCEDURE pr_cancel_booking(
    p_booking_id bigint,
    p_reason text DEFAULT NULL
)
AS $$
DECLARE
    v_status status_booking;
    v_pickup_date date;
    v_total_cost decimal(10,2);
    v_cancel_fee decimal(10,2) := 0;
    v_days_until_pickup int;
BEGIN
    SELECT booking_status, pickup_date
    INTO v_status, v_pickup_date
    FROM RentalBooking
    WHERE booking_id = p_booking_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking % does not exist', p_booking_id;
    END IF;

    IF v_status IN ('Canceled', 'Completed') THEN
        RAISE EXCEPTION 'Booking % cannot be canceled — current status is %',
            p_booking_id, v_status;
    END IF;

    v_days_until_pickup := v_pickup_date - CURRENT_DATE;

    -- Calculate cancellation fee based on how close to pickup
    SELECT i.total_amount INTO v_total_cost
    FROM Invoice i
    WHERE i.agreement_id = p_booking_id;

    IF v_total_cost IS NOT NULL THEN
        v_cancel_fee := CASE
            WHEN v_days_until_pickup < 1 THEN v_total_cost
            WHEN v_days_until_pickup < 3 THEN ROUND((v_total_cost * 0.50)::numeric, 2)
            WHEN v_days_until_pickup < 7 THEN ROUND((v_total_cost * 0.25)::numeric, 2)
            ELSE 0
        END;
    END IF;

    -- Cancel the booking
    UPDATE RentalBooking
    SET booking_status = 'Canceled'
    WHERE booking_id = p_booking_id;

    -- If an agreement already existed, terminate it
    -- The tr_after_agreement_status_change trigger will release the vehicle automatically
    IF EXISTS (SELECT 1 FROM RentalAgreement WHERE agreement_id = p_booking_id) THEN
        UPDATE RentalAgreement
        SET status = 'Terminated'
        WHERE agreement_id = p_booking_id;
    END IF;

    -- Apply cancellation fee to invoice if one exists
    IF v_cancel_fee > 0 THEN
        UPDATE Invoice
        SET additional_fees = COALESCE(additional_fees, 0) + v_cancel_fee, total_amount    = total_amount + v_cancel_fee
        WHERE agreement_id = p_booking_id;
    END IF;

    RAISE NOTICE 'Booking % canceled. Cancellation fee: %MKD. Reason: %',
        p_booking_id, v_cancel_fee, COALESCE(p_reason, 'Not specified');
END;
$$ LANGUAGE plpgsql;

-----------------------------------------------PARTITIONING-------------------------------------------------------------

CREATE TABLE RentalAgreement_Partitioned (
    agreement_id bigint primary key REFERENCES RentalBooking (booking_id) ON DELETE CASCADE ON UPDATE CASCADE,
    vehicle_id bigint REFERENCES Vehicle (vehicle_id) ON DELETE SET NULL ON UPDATE CASCADE,
    start_date date NOT NULL,
    end_date date NOT NULL,
    total_cost decimal(10, 2) NOT NULL,
    status status_agreement NOT NULL,
    CONSTRAINT chk_agreement_dates CHECK (end_date >= start_date)
) PARTITION BY HASH(agreement_id);

CREATE TABLE ra_part_0 PARTITION OF RentalAgreement_Partitioned FOR VALUES WITH (MODULUS 4, REMAINDER 0);
CREATE TABLE ra_part_1 PARTITION OF RentalAgreement_Partitioned FOR VALUES WITH (MODULUS 4, REMAINDER 1);
CREATE TABLE ra_part_2 PARTITION OF RentalAgreement_Partitioned FOR VALUES WITH (MODULUS 4, REMAINDER 2);
CREATE TABLE ra_part_3 PARTITION OF RentalAgreement_Partitioned FOR VALUES WITH (MODULUS 4, REMAINDER 3);

INSERT INTO RentalAgreement_Partitioned
SELECT * FROM RentalAgreement;

CREATE TABLE MaintenanceRecord_Partitioned (
    record_id bigserial,
    vehicle_id bigint REFERENCES Vehicle (vehicle_id) ON DELETE SET NULL ON UPDATE CASCADE,
    manager_id bigint REFERENCES Manager (manager_id) ON DELETE SET NULL ON UPDATE CASCADE,
    company_id bigint REFERENCES Company (company_id) ON DELETE SET NULL ON UPDATE CASCADE,
    maintenance_type type_maintenance NOT NULL,
    service_date timestamptz NOT NULL,
    cost decimal(7, 2) CHECK (cost >= 0),
    PRIMARY KEY (record_id, maintenance_type)
) PARTITION BY LIST(maintenance_type);

CREATE TABLE mr_routine PARTITION OF MaintenanceRecord_Partitioned FOR VALUES IN ('Routine');
CREATE TABLE mr_repair PARTITION OF MaintenanceRecord_Partitioned FOR VALUES IN ('Repair');
CREATE TABLE mr_bodywork PARTITION OF MaintenanceRecord_Partitioned FOR VALUES IN ('Bodywork');
CREATE TABLE mr_cleaning PARTITION OF MaintenanceRecord_Partitioned FOR VALUES IN ('Cleaning');

INSERT INTO MaintenanceRecord_Partitioned
SELECT * FROM MaintenanceRecord;

CREATE TABLE RentalBooking_Partitioned (
    booking_id bigserial,
    customer_id bigint REFERENCES Customer (customer_id) ON DELETE SET NULL ON UPDATE CASCADE,
    pickup_branch_id bigint REFERENCES Branch (branch_id) ON DELETE SET NULL ON UPDATE CASCADE,
    return_branch_id bigint REFERENCES Branch (branch_id) ON DELETE SET NULL ON UPDATE CASCADE,
    discount bigint REFERENCES Discount (discount_id) ON DELETE SET NULL ON UPDATE CASCADE,
    model_id bigint NOT NULL REFERENCES VehicleModel (model_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    booking_date timestamptz NOT NULL,
    pickup_date date NOT NULL,
    return_date date,
    booking_status status_booking NOT NULL,
    additional_fees decimal(6, 2),
    CONSTRAINT chk_booking_dates CHECK (return_date >= pickup_date),
    CONSTRAINT chk_pickup_vs_booking CHECK (pickup_date >= booking_date::date),
    PRIMARY KEY(booking_id, booking_date)
) PARTITION BY RANGE(booking_date);

CREATE TABLE rb_2025 PARTITION OF RentalBooking_Partitioned FOR VALUES FROM ('2025-01-01') TO ('2026-01-01');
CREATE TABLE rb_2026 PARTITION OF RentalBooking_Partitioned FOR VALUES FROM ('2026-01-01') TO ('2027-01-01');

INSERT INTO RentalBooking_Partitioned
SELECT * FROM RentalBooking;
