CREATE TRIGGER trg_LOP_TruongLop
ON LOP
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN HOCVIEN hv ON i.TRGLOP = hv.MAHV
        WHERE hv.MALOP <> i.MALOP
    )
    BEGIN
        RAISERROR(N'Lớp trưởng phải là học viên của lớp đó', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_HV_TruongLop
ON HOCVIEN
AFTER UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN LOP l ON i.MAHV = l.TRGLOP
        WHERE i.MALOP <> l.MALOP
    )
    BEGIN
        RAISERROR(N'Học viên đang là lớp trưởng nên không thể chuyển lớp', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_KHOA_TrgKhoa
ON KHOA
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN GIAOVIEN gv ON i.TRGKHOA = gv.MAGV
        WHERE gv.MAKHOA <> i.MAKHOA OR gv.HOCVI NOT IN ('TS', 'PTS')
    )
    BEGIN
        RAISERROR(N'Trưởng khoa phải là giáo viên thuộc khoa và có học vị TS hoặc PTS', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_GV_TrgKhoa
ON GIAOVIEN
AFTER UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN KHOA k ON i.MAGV = k.TRGKHOA
        WHERE i.MAKHOA <> k.MAKHOA OR i.HOCVI NOT IN ('TS', 'PTS')
    )
    BEGIN
        RAISERROR(N'Giáo viên đang là trưởng khoa phải thuộc khoa và có học vị TS hoặc PTS', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_KQT_NgayThi
ON KETQUATHI
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN HOCVIEN hv ON i.MAHV = hv.MAHV
        JOIN GIANGDAY gd ON hv.MALOP = gd.MALOP AND i.MAMH = gd.MAMH
        WHERE i.NGTHI < gd.DENNGAY
    )
    BEGIN
        RAISERROR(N'Học viên chỉ được thi khi lớp đã học xong môn học này', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_GD_NgayThi
ON GIANGDAY
AFTER UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN HOCVIEN hv ON i.MALOP = hv.MALOP
        JOIN KETQUATHI kq ON hv.MAHV = kq.MAHV AND i.MAMH = kq.MAMH
        WHERE kq.NGTHI < i.DENNGAY
    )
    BEGIN
        RAISERROR(N'Ngày kết thúc môn học không được sau ngày thi của học viên', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_GD_ToiDa3Mon
ON GIANGDAY
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM GIANGDAY gd
        JOIN INSERTED i ON gd.MALOP = i.MALOP AND gd.HOCKY = i.HOCKY AND gd.NAM = i.NAM
        GROUP BY gd.MALOP, gd.HOCKY, gd.NAM
        HAVING COUNT(*) > 3
    )
    BEGIN
        RAISERROR(N'Mỗi học kỳ của một năm học, một lớp chỉ được học tối đa 3 môn', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_HV_SiSo
ON HOCVIEN
AFTER INSERT, DELETE, UPDATE
AS
BEGIN
    UPDATE LOP
    SET SISO = (
        SELECT COUNT(*)
        FROM HOCVIEN
        WHERE MALOP = LOP.MALOP
    )
    WHERE MALOP IN (
        SELECT MALOP FROM INSERTED
        UNION
        SELECT MALOP FROM DELETED
    );
END;
GO

CREATE TRIGGER trg_LOP_SiSo
ON LOP
AFTER UPDATE
AS
BEGIN
    IF UPDATE(SISO)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM INSERTED i
            WHERE i.SISO <> (
                SELECT COUNT(*)
                FROM HOCVIEN
                WHERE MALOP = i.MALOP
            )
        )
        BEGIN
            RAISERROR(N'Sỉ số lớp phải bằng số lượng học viên thuộc lớp đó', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END
END;
GO

CREATE TRIGGER trg_DK_KiemTra
ON DIEUKIEN
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        WHERE i.MAMH = i.MAMH_TRUOC
           OR EXISTS (
               SELECT 1
               FROM DIEUKIEN dk
               WHERE dk.MAMH = i.MAMH_TRUOC AND dk.MAMH_TRUOC = i.MAMH
           )
    )
    BEGIN
        RAISERROR(N'Vi phạm ràng buộc môn học điều kiện', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_GV_MucLuong
ON GIAOVIEN
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN GIAOVIEN gv ON ISNULL(i.HOCVI, '') = ISNULL(gv.HOCVI, '')
                        AND ISNULL(i.HOCHAM, '') = ISNULL(gv.HOCHAM, '')
                        AND i.HESO = gv.HESO
        WHERE i.MUCLUONG <> gv.MUCLUONG
    )
    BEGIN
        RAISERROR(N'Các giáo viên có cùng học vị, học hàm, hệ số lương thì mức lương phải bằng nhau', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_KQT_ThiLai
ON KETQUATHI
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        WHERE i.LANTHI > 1
          AND NOT EXISTS (
              SELECT 1
              FROM KETQUATHI kq
              WHERE kq.MAHV = i.MAHV
                AND kq.MAMH = i.MAMH
                AND kq.LANTHI = i.LANTHI - 1
                AND kq.DIEM < 5
          )
    )
    OR EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN KETQUATHI kq ON i.MAHV = kq.MAHV
                         AND i.MAMH = kq.MAMH
                         AND kq.LANTHI = i.LANTHI + 1
        WHERE i.DIEM >= 5
    )
    BEGIN
        RAISERROR(N'Học viên chỉ được thi lại khi điểm lần thi trước dưới 5', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_KQT_NgayThiSau
ON KETQUATHI
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN KETQUATHI kq ON i.MAHV = kq.MAHV AND i.MAMH = kq.MAMH
        WHERE (i.LANTHI > kq.LANTHI AND i.NGTHI <= kq.NGTHI)
           OR (i.LANTHI < kq.LANTHI AND i.NGTHI >= kq.NGTHI)
    )
    BEGIN
        RAISERROR(N'Ngày thi của lần thi sau phải lớn hơn ngày thi của lần thi trước', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_KQT_MonDaHoc
ON KETQUATHI
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN HOCVIEN hv ON i.MAHV = hv.MAHV
        WHERE NOT EXISTS (
            SELECT 1
            FROM GIANGDAY gd
            WHERE gd.MALOP = hv.MALOP
              AND gd.MAMH = i.MAMH
              AND gd.DENNGAY <= i.NGTHI
        )
    )
    BEGIN
        RAISERROR(N'Học viên chỉ được thi những môn mà lớp đã học xong', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_GD_MonDaHoc
ON GIANGDAY
AFTER DELETE, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM DELETED d
        JOIN HOCVIEN hv ON d.MALOP = hv.MALOP
        JOIN KETQUATHI kq ON hv.MAHV = kq.MAHV AND d.MAMH = kq.MAMH
        WHERE NOT EXISTS (
            SELECT 1
            FROM GIANGDAY gd
            WHERE gd.MALOP = hv.MALOP
              AND gd.MAMH = kq.MAMH
              AND gd.DENNGAY <= kq.NGTHI
        )
    )
    BEGIN
        RAISERROR(N'Không thể xóa hoặc sửa vì đã có học viên thi môn này', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_GD_ThuTuMon
ON GIANGDAY
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN DIEUKIEN dk ON i.MAMH = dk.MAMH
        WHERE NOT EXISTS (
            SELECT 1
            FROM GIANGDAY gd
            WHERE gd.MALOP = i.MALOP
              AND gd.MAMH = dk.MAMH_TRUOC
              AND gd.DENNGAY <= i.TUNGAY
        )
    )
    OR EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN DIEUKIEN dk ON i.MAMH = dk.MAMH_TRUOC
        JOIN GIANGDAY gd ON gd.MALOP = i.MALOP AND gd.MAMH = dk.MAMH
        WHERE gd.TUNGAY < i.DENNGAY
    )
    BEGIN
        RAISERROR(N'Phải học xong các môn học trước mới được học môn liền sau', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_GD_Khoa
ON GIANGDAY
AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN GIAOVIEN gv ON i.MAGV = gv.MAGV
        JOIN MONHOC mh ON i.MAMH = mh.MAMH
        WHERE gv.MAKHOA <> mh.MAKHOA
    )
    BEGIN
        RAISERROR(N'Giáo viên chỉ được phân công dạy môn thuộc khoa mình phụ trách', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_GV_Khoa
ON GIAOVIEN
AFTER UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN GIANGDAY gd ON i.MAGV = gd.MAGV
        JOIN MONHOC mh ON gd.MAMH = mh.MAMH
        WHERE i.MAKHOA <> mh.MAKHOA
    )
    BEGIN
        RAISERROR(N'Không thể đổi khoa vì giáo viên đang được phân công dạy môn của khoa cũ', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

CREATE TRIGGER trg_MH_Khoa
ON MONHOC
AFTER UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM INSERTED i
        JOIN GIANGDAY gd ON i.MAMH = gd.MAMH
        JOIN GIAOVIEN gv ON gd.MAGV = gv.MAGV
        WHERE i.MAKHOA <> gv.MAKHOA
    )
    BEGIN
        RAISERROR(N'Không thể đổi khoa phụ trách môn học vì đã có giáo viên giảng dạy', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO
