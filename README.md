# smart-movie-booking-system
Database System Term Project - Smart Movie Ticket Booking System

電影訂票系統 執行說明（Windows）

一、先安裝這些
1. .NET 9 SDK
2. SQL Server 2025 Express（執行個體名稱用預設的 SQLEXPRESS）。一定要 2025 版，AI 功能需要。
3. SQL Server Management Studio (SSMS)

二、建立資料庫（只做一次）
1. 把 ZIP 解壓縮。
2. 開啟 SSMS，連線到 localhost\SQLEXPRESS（勾選「信任伺服器憑證」）。
3. 用 SSMS 開啟 smart-movie-booking-system\Database\setup_all.sql，按 F5。
4. 訊息最後出現「資料庫建立完成」就成功了。
   如果已經有 MovieBookingSystem_New 資料庫，會顯示「已經存在，沒有做任何變更」，
   後面可能跟著幾行紅字，可以忽略（資料不會被改）。要重建請先刪除舊資料庫。
5.（選用）要讓營收報表有資料：再執行 Database\demo_bookings.sql。

三、啟動網站
1. 在 smart-movie-booking-system\Backend\MovieBookingWebNew 資料夾開啟終端機。
2. 輸入：dotnet run
   第一次會下載套件，需要網路。
3. 瀏覽器開 http://localhost:5096
4. 停止網站：在終端機按 Ctrl + C

四、帳號
先在網站上註冊。要看管理功能和營收報表，到 SSMS 執行（Email 換成你註冊的）：

   USE MovieBookingSystem_New;
   UPDATE Member SET Role = 'Admin' WHERE Email = '你的Email';

改完要登出再登入。

想試「未滿 18 歲不能訂限制級電影」：再註冊一個帳號，生日填未滿 18 歲的日期，
然後訂「（範例）限制級示範片」（每天晚上 11 點有一場），會被系統擋下來。
訂票付款方式只有「臨櫃付款」，訂票時不需要付錢。

五、AI 助理（選用，沒做也能用其他功能）
1. 到 https://aistudio.google.com/apikey 申請自己的 API 金鑰。
2. 在 smart-movie-booking-system 資料夾「旁邊」建一個 secrets 資料夾：

   某個資料夾\
     smart-movie-booking-system\
     secrets\
       gemini-key.txt

3. 把金鑰貼進 gemini-key.txt 存檔。金鑰不要傳給別人、不要上傳 GitHub。
   （記事本存檔時注意檔名不要變成 gemini-key.txt.txt）

六、真實電影資料（選用）
沒做這步，看到的是虛構的範例電影。
1. 到 https://www.themoviedb.org 申請自己的「API 讀取存取權杖」。
2. 把權杖貼到 secrets\tmdb-token.txt。
3. 在 smart-movie-booking-system 資料夾開啟 PowerShell，輸入：

   powershell -ExecutionPolicy Bypass -File .\Database\import_tmdb.ps1

   （-ExecutionPolicy Bypass 只讓這一次可以執行這個腳本。）

七、常見問題
- 連不上資料庫：打開 Backend\MovieBookingWebNew\appsettings.json，
  把 Server= 改成你的 SQL Server 名稱。
- 場次都過期了：在 SSMS 執行
   USE MovieBookingSystem_New; EXEC usp_GenerateSessions @Days = 14;
