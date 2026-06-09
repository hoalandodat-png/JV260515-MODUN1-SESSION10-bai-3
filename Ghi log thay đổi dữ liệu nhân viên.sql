CREATE SCHEMA c;
-- BƯỚC 1: Tạo bảng Nhân viên (employees)
CREATE TABLE c.employees (
                           id SERIAL PRIMARY KEY,
                           name VARCHAR(255) NOT NULL,
                           position VARCHAR(100),
                           salary DECIMAL(15, 2)
);

-- BƯỚC 2: Tạo bảng Nhật ký hệ thống (employees_log)
CREATE TABLE c.employees_log (
                               log_id SERIAL PRIMARY KEY,
                               employee_id INT, -- ID của nhân viên bị thay đổi
                               operation VARCHAR(10), -- Hành động: INSERT, UPDATE, DELETE
                               old_data JSONB, -- Dữ liệu CŨ được đóng gói thành cục JSON
                               new_data JSONB, -- Dữ liệu MỚI được đóng gói thành cục JSON
                               change_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP -- Thời điểm hệ thống ghi nhận
);

-- BƯỚC 3: Viết Trigger Function xử lý logic phân luồng (TG_OP)
CREATE OR REPLACE FUNCTION audit_employee_changes()
    RETURNS TRIGGER AS $$
BEGIN
    -- Nhánh 1: Nếu là sự kiện THÊM MỚI (Không có dữ liệu cũ)
    IF (TG_OP = 'INSERT') THEN
        INSERT INTO c.employees_log (employee_id, operation, old_data, new_data)
        VALUES (NEW.id, 'INSERT', NULL, to_jsonb(NEW));
        RETURN NEW;

        -- Nhánh 2: Nếu là sự kiện CẬP NHẬT (Có cả cũ và mới)
    ELSIF (TG_OP = 'UPDATE') THEN
        INSERT INTO c.employees_log (employee_id, operation, old_data, new_data)
        VALUES (NEW.id, 'UPDATE', to_jsonb(OLD), to_jsonb(NEW));
        RETURN NEW;

        -- Nhánh 3: Nếu là sự kiện XÓA BỎ (Không có dữ liệu mới)
    ELSIF (TG_OP = 'DELETE') THEN
        INSERT INTO c.employees_log (employee_id, operation, old_data, new_data)
        -- Lưu ý: Lúc này phải lấy ID từ biến OLD vì NEW không tồn tại nữa
        VALUES (OLD.id, 'DELETE', to_jsonb(OLD), NULL);
        RETURN OLD;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- BƯỚC 4: Lắp ráp Trigger vào Bảng (Chạy AFTER để đảm bảo lệnh đã thành công mới ghi log)
CREATE TRIGGER trg_audit_employees
    AFTER INSERT OR UPDATE OR DELETE ON c.employees
    FOR EACH ROW
EXECUTE FUNCTION audit_employee_changes();

-- BƯỚC 5: THỰC HÀNH KIỂM TRA (TESTING)

-- 5.1. Test INSERT (Thêm nhân viên mới)
INSERT INTO c.employees (name, position, salary)
VALUES ('Đỗ Phú Đạt', 'Fresher Developer', 10000.00);

-- 5.2. Test UPDATE (Tăng lương và thăng chức)
UPDATE c.employees
SET position = 'Junior Developer', salary = 15000.00
WHERE name = 'Đỗ Phú Đạt';

-- 5.3. Test DELETE (Xóa nhân viên)
DELETE FROM c.employees WHERE name = 'Đỗ Phú Đạt';

-- 5.4. XEM THÀNH QUẢ CUỐI CÙNG LƯU TRONG LOG
SELECT * FROM c.employees_log ORDER BY change_time ASC;