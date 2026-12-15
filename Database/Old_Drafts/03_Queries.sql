--修改指定電影在指定影廳的場次票價
UPDATE Sessions
SET Price = 300
WHERE MovieID = 3 AND AuditoriumID =2;

-- 確認該電影的場次與票價
SELECT SessionID, MovieID, AuditoriumID, StartTime, Price
FROM Sessions
WHERE MovieID = 3;

--資料刪除測試
INSERT INTO Genres (GenreName)VALUES 
(N'刪除測試分類');

SELECT GenreID, Genrename
FROM Genres
ORDER BY GenreID ASC;

DELETE FROM Genres
WHERE GenreID = 12;

SELECT GenreID, GenreName
FROM Genres
WHERE GenreID = 12;

--查詢會員訂單與座位
SELECT
    Mem.Name AS 會員姓名,
    O.OrderID AS 訂單編號,
    O.OrderDate AS 訂單日期,
    M.Title AS 電影名稱,
    S.StartTime AS 放映時間,
    T.TicketID AS 電影票編號,
    T.TicketType AS 票種,
    C.Name AS 電影院名稱,
    A.Name AS 影廳名稱,
    Seats.SeatRow AS 座位排數,
    Seats.SeatNo AS 座位號碼
FROM Members AS Mem
JOIN Orders AS O
    ON Mem.MemberID = O.MemberID
JOIN Tickets AS T
    ON O.OrderID = T.OrderID
JOIN Sessions AS S
    ON T.SessionID = S.SessionID
JOIN Movies AS M
    ON S.MovieID = M.MovieID
JOIN Seats
    ON T.SeatID = Seats.SeatID
JOIN Auditoriums AS A
    ON Seats.AuditoriumID = A.AuditoriumID
JOIN Cinemas AS C
    ON A.CinemaID = C.CinemaID
WHERE Mem.MemberID = 2;

--查詢座位狀態(場次3為例)
SELECT
    Se.SeatID,
    Se.SeatRow AS 座位排,
    Se.SeatNo AS 座位號,
    CASE
        WHEN T.TicketID IS NOT NULL
            THEN N'已售出'
        ELSE N'可選'
    END AS 座位狀態
FROM Sessions AS S
JOIN Seats AS Se
    ON Se.AuditoriumID = S.AuditoriumID
LEFT JOIN Tickets AS T
    ON T.SessionID = S.SessionID
    AND T.SeatID = Se.SeatID
WHERE S.SessionID = 3
ORDER BY Se.SeatRow, Se.SeatNo;

-- =========================================
-- 防止重複售票測試
-- 預期結果：違反 UNIQUE KEY，新增失敗
-- 執行此段時會出現預期中的錯誤
-- =========================================

-- 以下語句只用於測試，不要當成正常新增票券
-- INSERT INTO Tickets
--     (TicketID, OrderID, SessionID, SeatID, TicketType, ActualPrice)
-- VALUES
--     ('TEST-DUPLICATE', 1, 3, 14, N'全票', 300);

--統計每部電影的售票數與營收
SELECT
    M.Title AS 電影名稱,
    COUNT(T.TicketID) AS 售出票數,
    COALESCE(SUM(T.ActualPrice), 0) AS 總營收
FROM Movies AS M
LEFT JOIN Sessions AS S
    ON M.MovieID = S.MovieID
LEFT JOIN Tickets AS T
    ON S.SessionID = T.SessionID
GROUP BY M.MovieID, M.Title
ORDER BY 總營收 DESC;

--查詢總營收至少 800 元
SELECT
    M.Title AS 電影名稱,
    SUM(T.ActualPrice) AS 總營收
FROM Movies AS M
JOIN Sessions AS S
    ON M.MovieID = S.MovieID
JOIN Tickets AS T
    ON S.SessionID = T.SessionID
GROUP BY M.MovieID, M.Title
HAVING SUM(T.ActualPrice) >= 800;

--查詢總營收至少 1600 元
SELECT
    M.Title AS 電影名稱,
    SUM(T.ActualPrice) AS 總營收
FROM Movies AS M
JOIN Sessions AS S
    ON M.MovieID = S.MovieID
JOIN Tickets AS T
    ON S.SessionID = T.SessionID
GROUP BY M.MovieID, M.Title
HAVING SUM(T.ActualPrice) >= 1600;





