
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;

namespace MovieBookingWeb.Controllers
{
    public class DatabaseTestController : Controller
    {
        private readonly IConfiguration _configuration;

        public DatabaseTestController(IConfiguration configuration)
        {
            _configuration = configuration;
        }

        public IActionResult Index()
        {
            // 只在開發環境開放，對外部署時不顯示資料庫資訊
            if (!HttpContext.RequestServices.GetRequiredService<IWebHostEnvironment>().IsDevelopment())
            {
                return NotFound();
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection");

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = "SELECT DB_NAME()";

                using (SqlCommand command = new SqlCommand(sql, connection))
                {
                    string databaseName = command.ExecuteScalar().ToString();

                    return Content("資料庫連線成功！目前資料庫：" + databaseName);
                }
            }
        }
    }
}
