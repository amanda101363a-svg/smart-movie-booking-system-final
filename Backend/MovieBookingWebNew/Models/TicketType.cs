namespace MovieBookingWeb.Models
{
    public class TicketType
    {
        public int TicketTypeID { get; set; }

        public string TypeName { get; set; } = "";

        public decimal DiscountRate { get; set; }
    }
}