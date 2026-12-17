CREATE TRIGGER trg_HD_NgayMua
ON HOADON
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN KHACHHANG kh ON i.MAKH = kh.MAKH
        WHERE i.NGHD < kh.NGDK
    )
    BEGIN
        RAISERROR(N'Ngày mua hàng phải lớn hơn hoặc bằng ngày đăng ký', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_KH_NgayDK
ON KHACHHANG
AFTER UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN HOADON hd ON i.MAKH = hd.MAKH
        WHERE hd.NGHD < i.NGDK
    )
    BEGIN
        RAISERROR(N'Ngày đăng ký phải nhỏ hơn hoặc bằng ngày mua hàng', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_HD_NgayBan
ON HOADON
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN NHANVIEN nv ON i.MANV = nv.MANV
        WHERE i.NGHD < nv.NGVL
    )
    BEGIN
        RAISERROR(N'Ngày bán hàng phải lớn hơn hoặc bằng ngày vào làm', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_NV_NgayVL
ON NHANVIEN
AFTER UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN HOADON hd ON i.MANV = hd.MANV
        WHERE hd.NGHD < i.NGVL
    )
    BEGIN
        RAISERROR(N'Ngày vào làm phải nhỏ hơn hoặc bằng ngày bán hàng', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_CTHD_TonTai
ON CTHD
AFTER DELETE, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM DELETED d
        JOIN HOADON hd ON d.SOHD = hd.SOHD
        WHERE NOT EXISTS (
            SELECT 1
            FROM CTHD ct
            WHERE ct.SOHD = d.SOHD
        )
    )
    BEGIN
        RAISERROR(N'Mỗi hóa đơn phải có ít nhất một chi tiết hóa đơn', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_CTHD_TriGia
ON CTHD
AFTER INSERT, DELETE, UPDATE
AS
BEGIN
    UPDATE HOADON
    SET TRIGIA = ISNULL((
        SELECT SUM(ct.SL * sp.GIA)
        FROM CTHD ct
        JOIN SANPHAM sp ON ct.MASP = sp.MASP
        WHERE ct.SOHD = HOADON.SOHD
    ), 0)
    WHERE SOHD IN (
        SELECT SOHD FROM INSERTED
        UNION
        SELECT SOHD FROM DELETED
    );
END;
GO

CREATE TRIGGER trg_SP_TriGia
ON SANPHAM
AFTER UPDATE
AS
BEGIN
    IF UPDATE(GIA)
    BEGIN
        UPDATE HOADON
        SET TRIGIA = ISNULL((
            SELECT SUM(ct.SL * sp.GIA)
            FROM CTHD ct
            JOIN SANPHAM sp ON ct.MASP = sp.MASP
            WHERE ct.SOHD = HOADON.SOHD
        ), 0)
        WHERE SOHD IN (
            SELECT DISTINCT ct.SOHD
            FROM CTHD ct
            JOIN INSERTED i ON ct.MASP = i.MASP
        );
    END
END;
GO

CREATE TRIGGER trg_HD_TriGia
ON HOADON
AFTER UPDATE
AS
BEGIN
    IF UPDATE(TRIGIA)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM INSERTED i
            WHERE i.TRIGIA <> ISNULL((
                SELECT SUM(ct.SL * sp.GIA)
                FROM CTHD ct
                JOIN SANPHAM sp ON ct.MASP = sp.MASP
                WHERE ct.SOHD = i.SOHD
            ), 0)
        )
        BEGIN
            RAISERROR(N'Trị giá hóa đơn phải bằng tổng thành tiền các chi tiết hóa đơn', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END
END;
GO

CREATE TRIGGER trg_HD_DoanhSo
ON HOADON
AFTER INSERT, DELETE, UPDATE
AS
BEGIN
    UPDATE KHACHHANG
    SET DOANHSO = ISNULL((
        SELECT SUM(TRIGIA)
        FROM HOADON
        WHERE MAKH = KHACHHANG.MAKH
    ), 0)
    WHERE MAKH IN (
        SELECT MAKH FROM INSERTED WHERE MAKH IS NOT NULL
        UNION
        SELECT MAKH FROM DELETED WHERE MAKH IS NOT NULL
    );
END;
GO

CREATE TRIGGER trg_KH_DoanhSo
ON KHACHHANG
AFTER UPDATE
AS
BEGIN
    IF UPDATE(DOANHSO)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM INSERTED i
            WHERE i.DOANHSO <> ISNULL((
                SELECT SUM(TRIGIA)
                FROM HOADON
                WHERE MAKH = i.MAKH
            ), 0)
        )
        BEGIN
            RAISERROR(N'Doanh số khách hàng phải bằng tổng trị giá các hóa đơn đã mua', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END
END;
GO
