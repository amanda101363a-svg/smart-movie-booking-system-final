-- 產生展示用的模擬會員與訂單（假資料；用 demo_bookings_remove.sql 可全部刪除）
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

IF EXISTS (SELECT 1 FROM Member WHERE Email LIKE '%@demo.invalid')
BEGIN
    PRINT N'模擬資料已存在，不重複產生。';
    SET NOEXEC ON;
END
GO

-- 20 位模擬會員；密碼雜湊為無效值，無法登入
DECLARE @i INT = 1;
WHILE @i <= 20
BEGIN
    INSERT INTO Member (Name, Phone, Email, PasswordHash)
    VALUES (CONCAT(N'模擬會員', @i), '0900000000', CONCAT('member', @i, '@demo.invalid'), 'AA==');
    SET @i += 1;
END

-- 300 筆訂單，透過原本的訂票預存程序建立，座位狀態與金額才會一致
DECLARE @n INT = 1;
WHILE @n <= 300
BEGIN
    DECLARE @MemberID INT, @SessionID INT, @TypeID INT, @BookingID INT,
            @Count INT = 1 + ABS(CHECKSUM(NEWID())) % 4;
    DECLARE @Seats dbo.SeatIDList;
    DELETE FROM @Seats;

    SELECT TOP 1 @MemberID = MemberID FROM Member WHERE Email LIKE '%@demo.invalid' ORDER BY NEWID();
    SELECT TOP 1 @SessionID = SessionID FROM MovieSession
        WHERE IsActive = 1 AND StartTime > SYSDATETIME() ORDER BY NEWID();
    -- 全票約 60%、學生票 30%、敬老票 10%
    DECLARE @r INT = ABS(CHECKSUM(NEWID())) % 10;
    SELECT @TypeID = TicketTypeID FROM TicketType
        WHERE TypeName = CASE WHEN @r < 6 THEN N'全票' WHEN @r < 9 THEN N'學生票' ELSE N'敬老票' END;

    INSERT INTO @Seats
    SELECT TOP (@Count) SeatID FROM SessionSeat
    WHERE SessionID = @SessionID AND Status = 'Available'
    ORDER BY NEWID();

    INSERT INTO Booking (MemberID, SessionID, BookingCode, PaymentMethod, BookingDate)
    VALUES (@MemberID, @SessionID,
            CONCAT('DEMO', LEFT(REPLACE(CONVERT(VARCHAR(36), NEWID()), '-', ''), 20)),
            'Counter',
            DATEADD(MINUTE, -(ABS(CHECKSUM(NEWID())) % 20000), SYSDATETIME()));
    SET @BookingID = SCOPE_IDENTITY();

    EXEC usp_AddBookingSeats @BookingID, @MemberID, @SessionID, @TypeID, @Seats;
    SET @n += 1;
END
GO
SET NOEXEC OFF;
GO
