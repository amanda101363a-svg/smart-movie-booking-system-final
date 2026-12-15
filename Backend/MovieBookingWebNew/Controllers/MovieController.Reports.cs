using System.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;

namespace MovieBookingWeb.Controllers
{
    // 管理員營收報表
    public partial class MovieController
    {
        public IActionResult Reports()
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            using var connection = OpenConnection();

            DataTable Query(string sql)
            {
                var table = new DataTable();
                using var command = new SqlCommand(sql, connection);
                using var reader = command.ExecuteReader();
                table.Load(reader);
                return table;
            }

            // 總覽：COUNT、SUM
            ViewBag.Summary = Query(@"
                SELECT COUNT(DISTINCT BookingID) AS Orders,
                       COUNT(*) AS Tickets,
                       ISNULL(SUM(Price), 0) AS Revenue
                FROM vw_TicketSales;").Rows[0];

            // 欄位名稱直接作為網頁表頭
            var reports = new List<(string Title, DataTable Data)>
            {
                ("電影營收排行", Query(@"
                    SELECT MovieTitle AS 電影,
                           COUNT(*) AS 售票數,
                           SUM(Price) AS 營收
                    FROM vw_TicketSales
                    GROUP BY MovieID, MovieTitle
                    ORDER BY 營收 DESC;")),

                ("影城營收排行", Query(@"
                    SELECT c.Region AS 地區,
                           c.CinemaName AS 影城,
                           COUNT(v.BookingSeatID) AS 售票數,
                           ISNULL(SUM(v.Price), 0) AS 營收
                    FROM Cinema c
                    LEFT JOIN vw_TicketSales v ON v.CinemaID = c.CinemaID
                    GROUP BY c.CinemaID, c.Region, c.CinemaName
                    ORDER BY 營收 DESC;")),

                ("熱門時段（售出 20 張以上）", Query(@"
                    SELECT CONVERT(CHAR(5), StartTime, 108) AS 開演時間,
                           COUNT(*) AS 售票數,
                           CAST(AVG(Price) AS DECIMAL(10,0)) AS 平均票價,
                           SUM(Price) AS 營收
                    FROM vw_TicketSales
                    GROUP BY CONVERT(CHAR(5), StartTime, 108)
                    HAVING COUNT(*) >= 20
                    ORDER BY 售票數 DESC;")),

                ("票種分布", Query(@"
                    SELECT TypeName AS 票種,
                           COUNT(*) AS 售票數,
                           MIN(Price) AS 最低票價,
                           MAX(Price) AS 最高票價,
                           SUM(Price) AS 營收
                    FROM vw_TicketSales
                    GROUP BY TypeName
                    ORDER BY 售票數 DESC;"))
            };

            return View(reports);
        }
    }
}
