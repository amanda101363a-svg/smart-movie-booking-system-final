-- 1. 新增分類 (ID 會自動從 1, 2, 3 開始)
INSERT INTO Genres (GenreName) VALUES 
('動作'), 
('奇幻'),
('科幻'), 
('喜劇'), 
('恐怖'), 
('驚悚與懸疑'), 
('動畫'), 
('紀錄'),
('冒險'),
('劇情'),
('超級英雄');

-- 2. 新增電影
INSERT INTO Movies (Title, Duration, Rating, ReleaseDate, Score, Summary) VALUES 
(N'復仇者聯盟：末日崛起', 170, '保護級', '2026-12-16', 0.0, '漫威多重宇宙迎來前所未有的危機，來自不同宇宙的超級英雄必須再次集結，共同對抗強大的反派「末日博士」。雷神索爾、美國隊長、驚奇4超人及其他英雄將攜手面對可能毀滅整個多重宇宙的威脅，展開一場攸關所有世界命運的史詩對決。'),
(N'阿凡達：水之道', 192, '保護級', '2022-12-14', 7.6, '故事發生在第一集的十多年後，傑克與奈蒂莉已經組成家庭，與孩子們在潘朵拉星球上生活。然而，人類勢力再次入侵，迫使他們離開熟悉的家園，前往海洋部族尋求庇護。在適應全新環境的同時，一家人必須面對接踵而來的危機，為守護彼此與潘朵拉星球的未來而戰。');

-- 3. 新增電影與分類的對應關係 (沙丘是動作+科幻，哥吉拉是動作+科幻)
INSERT INTO Movie_Genre_Map (MovieID, GenreID) VALUES 
(1, 1), (1, 2), (1, 3), (1, 9), (1, 11), 
(2, 1), (2, 2), (2, 3), (2, 9);

-- 4. 新增管理員、會員
INSERT INTO Members (Name, Email, Password, Phone, Role) 
VALUES 
(N'系統管理員', 'admin@cinema.com', '123abcdefgh', '0900000000', 'admin'),
(N'一一', 'aaa@gmail.com', 'a1a1a1a1', '0912345678', 'user'),
(N'二二', 'bbb@gmail.com', 'b2b2b2b2', '0987654321', 'user');

-- 測試 DEFAULT 'user' 的功能 (故意不寫 Role 欄位)
INSERT INTO Members (Name, Email, Password, Phone) 
VALUES 
(N'三三', 'ccc@gmail.com', 'c3c3c3c3', '0911222333');

-- 5. 新增電影院
INSERT INTO Cinemas (Name, Address) 
VALUES 
(N'台北信義威秀影城', N'台北市信義區松壽路20號'),
(N'台北京站威秀影城', N'台北市大同區市民大道一段209號5樓');

-- 6. 新增影廳
INSERT INTO Auditoriums (CinemaID, Name) VALUES 
(1, 'IMAX廳'), 
(1, '1號廳'), 
(1, '2號廳');

INSERT INTO Auditoriums (CinemaID, Name) VALUES 
(2, '巨幕廳'), 
(2, 'VIP廳');

--7. 座位設定
-- 幫 1號 (台北信義威秀影城 IMAX廳 1號廳 2號廳) 建 A、B排的 1~3 號
INSERT INTO Seats (AuditoriumID, SeatRow, SeatNo) VALUES 
(1, 'A', 1), 
(1, 'A', 2), 
(1, 'A', 3),
(1, 'B', 1), 
(1, 'B', 2), 
(1, 'B', 3),
(2, 'A', 1), 
(2, 'A', 2), 
(2, 'A', 3),
(2, 'B', 1), 
(2, 'B', 2), 
(2, 'B', 3),
(3, 'A', 1), 
(3, 'A', 2), 
(3, 'A', 3),
(3, 'B', 1), 
(3, 'B', 2), 
(3, 'B', 3);

-- 幫 2號 (台北京站威秀影城 巨幕廳) 建 A、B排的 1~4 號 VIP廳建A排的 1~3號
INSERT INTO Seats (AuditoriumID, SeatRow, SeatNo) VALUES 
(4, 'A', 1), 
(4, 'A', 2), 
(4, 'A', 3),
(4, 'A', 4),
(4, 'B', 1), 
(4, 'B', 2), 
(4, 'B', 3),
(4, 'B', 4),
(5, 'A', 1), 
(5, 'A', 2), 
(5, 'A', 3);

-- 8. 新增場次
INSERT INTO Sessions (MovieID, AuditoriumID, StartTime, Price) VALUES 
(1, 1, '2026-12-16 14:00:00', 400), -- 假設 場次1 是 IMAX 廳，全票 400
(1, 2, '2026-12-16 15:30:00', 300), -- 假設 場次2 是1號廳，全票 300
(1, 3, '2026-12-16 17:00:00', 300); -- 假設 場次3 是2號廳，全票 300

--9. 新增訂單，總價600
INSERT INTO Orders (MemberID, OrderDate, TotalPrice, Status) 
VALUES 
(2, GETDATE(), 600.00, 0); 
-- (執行完這行，系統會自動給 OrderID = 1)

--10. 新增票券資料，OrderID 是 1(第一筆訂單)
INSERT INTO Tickets (TicketID, OrderID, SessionID, SeatID, TicketType, ActualPrice) 
VALUES 
('TK20261025-001', 1, 1, 1, N'全票', 400.00),
('TK20261025-002', 1, 1, 2, N'敬老票', 200.00);
----------------------------------------------------------------------------
--用於資料操作
--新增一部電影資料
INSERT INTO Movies (Title, Duration, Rating, ReleaseDate, Score, Summary) VALUES 
(N'劇場版吉伊卡哇 人魚島的秘密',
99, 
'保護級', 
'2026-07-31', 
8.0, 
'某天，當吉伊卡哇與小八貓在廣場休息時，兔兔突然臉上貼著一張傳單現身。小八貓確認傳單後發現，那是一張寫著「特別島嶼邀請函」的招待券。傳單上寫著：「在島上完成簡單的討伐即可獲得 100 倍報酬」、「限定島嶼拉麵與甜點，甜的鹹的全都實質免費」。被這些誘人條件吸引，吉伊卡哇一行人決定前往島嶼合宿。雖然海獺對傳單內容感到懷疑，但仍一同搭船出發。然而，在登陸島嶼後，等待著吉伊卡哇他們的究竟是……！？');

--確認新增電影資料的存在
SELECT MovieID, Title
FROM Movies
WHERE Title = N'劇場版吉伊卡哇 人魚島的秘密';

--綁定電影分類
INSERT INTO Movie_Genre_Map (MovieID, GenreID) VALUES 
(3, 7), (3, 9), (3, 10);

--確認電影分類結果
SELECT
    M.MovieID,
    M.Title,
    G.GenreName
FROM Movie_Genre_Map AS MGM
JOIN Movies AS M
    ON MGM.MovieID = M.MovieID
JOIN Genres AS G
    ON MGM.GenreID = G.GenreID
ORDER BY M.MovieID, G.GenreID;

--新增場次
INSERT INTO Sessions (MovieID, AuditoriumID, StartTime, Price) VALUES 
(3, 1, '2026-07-31 14:00:00', 400), 
(3, 2, '2026-08-01 15:30:00', 200), 
(3, 3, '2026-08-01 17:00:00', 300);

--確認場次
SELECT
    M.MovieID,
    M.Title AS 電影名稱,
    A.AuditoriumID AS 影廳編號,
    S.StartTime AS 放映時間,
    S.Price AS 票價
FROM Movies AS M
JOIN Sessions AS S
    ON M.MovieID = S.MovieID
JOIN Auditoriums AS A
    ON S.AuditoriumID = A.AuditoriumID
ORDER BY M.MovieID, A.AuditoriumID;

-- 新增訂單
INSERT INTO Orders (MemberID, OrderDate, TotalPrice, Status) 
VALUES 
(3, GETDATE(), 1020.00, 0),
(4, GETDATE(), 1540.00, 0);

-- 新增票券資料
INSERT INTO Tickets(TicketID, OrderID, SessionID, SeatID, TicketType, ActualPrice)
VALUES
('TK20261025-003', 2, 3, 14, N'學生票', 240.00),
('TK20261025-004', 2, 3, 15, N'學生票', 240.00),
('TK20261026-005', 2, 3, 17, N'學生票', 240.00),
('TK20261026-006', 2, 3, 18, N'全票', 300.00),
('TK20261026-007', 3, 4, 5, N'全票', 400.00),
('TK20261026-008', 3, 6, 14, N'全票', 300.00),
('TK20261026-009', 3, 6, 15, N'全票', 300.00),
('TK20261026-010', 3, 6, 16, N'敬老票', 150.00),
('TK20261026-011', 3, 6, 17, N'敬老票', 150.00),
('TK20261026-012', 3, 6, 18, N'學生票', 240.00);

--查詢訂單 
SELECT
    T.TicketID AS 電影票編號,
    O.OrderID AS 訂單編號,
    M.Title AS 電影名稱,
    S.SessionID AS 場次編號,
    S.StartTime AS 放映時間,
    A.AuditoriumID AS 影廳編號,
    Se.SeatRow AS 座位排,
    Se.SeatNo AS 座位號,
    T.TicketType AS 票種,
    T.ActualPrice AS 實付票價
FROM Tickets AS T
JOIN Orders AS O
    ON T.OrderID = O.OrderID
JOIN Sessions AS S
    ON T.SessionID = S.SessionID
JOIN Movies AS M
    ON S.MovieID = M.MovieID
JOIN Seats AS Se
    ON T.SeatID = Se.SeatID
JOIN Auditoriums AS A
    ON Se.AuditoriumID = A.AuditoriumID
WHERE T.TicketID LIKE 'TK202610%'
ORDER BY T.TicketID;
