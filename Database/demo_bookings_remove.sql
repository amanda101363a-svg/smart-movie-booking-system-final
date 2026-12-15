-- 刪除所有模擬會員與他們的訂單，並把座位改回可售
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

BEGIN TRANSACTION;

DECLARE @Booking TABLE (BookingID INT PRIMARY KEY);
INSERT INTO @Booking
SELECT b.BookingID FROM Booking b
INNER JOIN Member m ON m.MemberID = b.MemberID
WHERE m.Email LIKE '%@demo.invalid';

UPDATE ss SET ss.Status = 'Available'
FROM SessionSeat ss
INNER JOIN BookingSeat bs ON bs.SessionSeatID = ss.SessionSeatID
WHERE bs.TicketStatus = 'Active' AND bs.BookingID IN (SELECT BookingID FROM @Booking);

DELETE FROM OrderStatusLog WHERE BookingID IN (SELECT BookingID FROM @Booking);
DELETE FROM BookingSeat    WHERE BookingID IN (SELECT BookingID FROM @Booking);
DELETE FROM Booking        WHERE BookingID IN (SELECT BookingID FROM @Booking);
DELETE FROM Member         WHERE Email LIKE '%@demo.invalid';

COMMIT TRANSACTION;
GO
