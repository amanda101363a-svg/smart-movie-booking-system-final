-- 營收報表：View 與 Index（可重複執行）
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 每一張「有效」電影票一列，並接上電影、影城、場次資訊（JOIN 六張表）
CREATE OR ALTER VIEW vw_TicketSales
AS
SELECT bs.BookingSeatID, b.BookingID, bs.Price,
       m.MovieID, m.Title AS MovieTitle,
       c.CinemaID, c.CinemaName, c.Region,
       t.HallType, ms.SessionID, ms.StartTime, tt.TypeName
FROM BookingSeat bs
INNER JOIN Booking b       ON b.BookingID = bs.BookingID
INNER JOIN MovieSession ms ON ms.SessionID = b.SessionID
INNER JOIN Movie m         ON m.MovieID = ms.MovieID
INNER JOIN Theater t       ON t.TheaterID = ms.TheaterID
INNER JOIN Cinema c        ON c.CinemaID = t.CinemaID
INNER JOIN TicketType tt   ON tt.TicketTypeID = bs.TicketTypeID
WHERE bs.TicketStatus = 'Active';
GO

-- 報表常依訂單找票券；INCLUDE 讓查詢不必回到資料表讀取其他欄位
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'IX_BookingSeat_Booking' AND object_id = OBJECT_ID('BookingSeat'))
    CREATE INDEX IX_BookingSeat_Booking
    ON BookingSeat (BookingID)
    INCLUDE (Price, TicketStatus, TicketTypeID);
GO
