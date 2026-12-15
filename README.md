# smart-movie-booking-system
Database System Term Project - Smart Movie Ticket Booking System

---

## 🛠️ 環境建置說明

### 1. 建立資料庫
1. 打開專案中的 `Database/test.sql`，**全選並複製**全部內容。
2. 打開本機的 **SSMS (SQL Server Management Studio)**，點選「新增查詢 (New Query)」，貼上後按 **執行 (`F5`)**。
3. 腳本會自動建立 `MovieBookingSystem_New` 資料庫、14 張資料表、基礎測試資料與訂票/退票預存程序。
4. 接著開啟 `Database/upgrade_payment.sql` 並執行（新增訂單的付款方式欄位，付款方式只有臨櫃付款）。
5. 再執行 `Database/upgrade_cinemas.sql`（多影城、影廳、座位、範例電影與未來兩週場次）。之後要補場次可執行 `EXEC usp_GenerateSessions @Days = 14;`
6. 執行 `Database/upgrade_reports.sql`（營收報表用的 View 與 Index）。展示用模擬訂單：`Database/demo_bookings.sql`，刪除用 `demo_bookings_remove.sql`。
7. 執行 `Database/upgrade_ai.sql`（需 SQL Server 2025）。AI 助理的 Gemini 金鑰放在專案外的 `secrets/gemini-key.txt`，或設定環境變數 `Gemini__ApiKey`。**金鑰不可上傳 GitHub。**
8. 執行 `Database/upgrade_admin.sql`（會員生日欄位、管理員取消訂單座位的預存程序）。
9. 執行 `Database/upgrade_counter.sql`（把舊版資料庫改成臨櫃付款：移除儲值金、退款 Trigger 與最新消息；全新安裝時這支腳本不會做任何事）。
10. 執行 `Database/upgrade_bcnf.sql`（BCNF 修正：BookingSeat 改用 SessionSeatID 對應座位；舊資料庫執行後請再跑一次 `upgrade_admin.sql`，全新安裝不需要）。
11. 執行 `Database/upgrade_demo_adult.sql`（選用：新增一部限制級示範電影與場次，用來展示未滿 18 歲不能訂票）。
> ⚠️ **注意：** 請直接在空白查詢視窗執行即可（腳本內已包含建庫指令），若本機已存在同名資料庫請先刪除再重新執行，避免報錯。

### 2. 啟動網站程式
* `Backend/MovieBookingWebNew` 資料夾內含完整前後端專案（ASP.NET Core MVC），使用 **Visual Studio** 或 **VS Code** 開啟該資料夾即可。
* **資料庫連線設定：** 若啟動網站時連不上資料庫，請打開 `Backend/MovieBookingWebNew/appsettings.json`，將 `Server=` 改為你本機的 SQL Server 名稱（例如 `localhost` 或 `localhost\SQLEXPRESS`）。

### 3. 常用終端機指令（於 `Backend/MovieBookingWebNew` 路徑下執行）
* `dotnet build`：建置專案
* `dotnet run`：啟動網站
* `Ctrl + C`：停止網站

---

## 👥 測試帳號建置與權限設定

### 步驟一：於網站註冊 5 組測試帳號
啟動網站後，至註冊頁面依序建立以下 5 筆會員資料：

| 身分 | 姓名 | 電話 | Email | 密碼 |
| :--- | :--- | :--- | :--- | :--- |
| 一般會員 | 測試會員 | `0912345678` | `test20261202@example.com` | `Test123456` |
| 一般會員 | 一一 | `0987654321` | `1111@gmail.com` | `AAAA1111` |
| 一般會員 | 二二 | `0922222222` | `2222@gmail.com` | `ChangeTest2026` |
| 管理員 | 管理員 | `0924682468` | `2468@gmail.com` | `AA24682468` |
| 管理員 | 管理員2號 | `0913571357` | `1357@gmail.com` | `AA13571357` |

### 步驟二：於 SSMS 設定管理員權限
註冊完成後，打開 SSMS 新增查詢視窗，執行以下 SQL 將兩位管理員帳號升級為 `Admin`：

```sql
USE MovieBookingSystem_New;
GO

UPDATE Member
SET Role = 'Admin'
WHERE Email IN (
    '2468@gmail.com',
    '1357@gmail.com'
);
GO
```


上面的 SQL 執行後，可以用這段確認：
```sql
SELECT Name, Email, Role

FROM Member

ORDER BY MemberID;
```
### 預期：
測試會員、一一、二二：User；   
管理員、管理員2號：Admin
