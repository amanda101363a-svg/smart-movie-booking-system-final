# MovieBookingSystem_New ER 圖

資料來源：2026-12-09 直接從資料庫讀出的結構，已移除最新消息（News）與儲值金（Balance）（16 張資料表）。
貼到 https://mermaid.live 或支援 Mermaid 的編輯器就能看到圖，也可以匯出成 PNG / SVG。

```mermaid
erDiagram
    Cinema ||--o{ Theater : "有"
    Theater ||--o{ Seat : "有"
    Theater ||--o{ MovieSession : "播放"
    Movie ||--o{ MovieSession : "安排"
    Movie ||--o{ MovieGenre : ""
    Genre ||--o{ MovieGenre : ""
    MovieSession ||--o{ SessionSeat : "有"
    Seat ||--o{ SessionSeat : "對應"
    Member ||--o{ Booking : "下訂"
    MovieSession ||--o{ Booking : "被訂"
    Booking ||--o{ BookingSeat : "包含"
    SessionSeat ||--o| BookingSeat : "售出"
    TicketType ||--o{ BookingSeat : "票種"
    Booking ||--o{ OrderStatusLog : "狀態紀錄"
    Member ||--o{ OrderStatusLog : "操作者"
    Member ||--o{ AdminLog : "管理員紀錄"

    Member {
        int MemberID PK
        nvarchar Name
        varchar Phone
        varchar Email UK
        nvarchar PasswordHash
        varchar Role "User或Admin"
        datetime2 CreatedAt
        date BirthDate "生日，可為空"
    }
    Movie {
        int MovieID PK
        nvarchar Title
        nvarchar Rating "分級"
        nvarchar Description
        int Duration
        date ReleaseDate
        nvarchar PosterURL
        bit IsPublished
        datetime2 CreatedAt
    }
    Genre {
        int GenreID PK
        nvarchar GenreName UK
    }
    MovieGenre {
        int MovieID PK, FK
        int GenreID PK, FK
    }
    Cinema {
        int CinemaID PK
        nvarchar CinemaName
        nvarchar Address
        varchar Phone
        bit IsActive
        nvarchar Region "地區"
    }
    Theater {
        int TheaterID PK
        int CinemaID FK
        nvarchar TheaterName
        nvarchar HallType "一般/IMAX/4DX"
    }
    Seat {
        int SeatID PK
        int TheaterID FK
        nvarchar RowLabel
        int SeatNumber
        varchar SeatType "一般/輪椅"
        bit AisleAfter "後面有走道"
    }
    MovieSession {
        int SessionID PK
        int MovieID FK
        int TheaterID FK
        datetime2 StartTime
        decimal TicketBasePrice
        bit IsActive
        datetime2 CreatedAt
    }
    SessionSeat {
        int SessionSeatID PK
        int SessionID FK "與SeatID合起來唯一"
        int SeatID FK
        varchar Status "Available或Sold"
    }
    TicketType {
        int TicketTypeID PK
        nvarchar TypeName UK
        decimal DiscountRate
        bit IsActive
    }
    Booking {
        int BookingID PK
        int MemberID FK
        int SessionID FK
        varchar BookingCode UK
        datetime2 BookingDate
        varchar Status
        decimal TotalAmount
        varchar PaymentMethod "固定為Counter臨櫃付款"
    }
    BookingSeat {
        int BookingSeatID PK
        int BookingID FK
        int SessionSeatID FK
        int TicketTypeID FK
        varchar TicketNumber UK
        decimal Price
        varchar TicketStatus "Active或Cancelled"
    }
    OrderStatusLog {
        int LogID PK
        int BookingID FK
        int OperatorID FK
        varchar OldStatus
        varchar NewStatus
        datetime2 CreatedAt
    }
    AdminLog {
        int LogID PK
        int AdminID FK
        nvarchar Action
        datetime2 CreatedAt
    }
    FaqRule {
        int RuleID PK
        nvarchar Title UK
        nvarchar Content
    }
    AiDocument {
        varchar DocKey PK
        nvarchar Content
        vector Embedding "768維向量"
    }
```

## 說明

- **BookingSeat 到 SessionSeat：** 外鍵是 SessionSeatID（BCNF 修正後不再重複存 SessionID）。另有篩選過的唯一索引，同一場次同一座位只能有一張「有效」的票，取消後可以重新賣出。
- **FaqRule、AiDocument：** AI 助理（RAG）專用，沒有外鍵。AiDocument 的 DocKey 是「類型-編號」（例如 movie-10、rule-3），對應 View `vw_AiSource` 裡的資料。
- **OrderStatusLog.OperatorID：** 會員自己取消時是會員，管理員取消時是管理員。
- **MovieGenre**：電影與類型的多對多關聯表，兩個欄位合起來是主鍵。
