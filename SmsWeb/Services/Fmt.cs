using System.Globalization;

namespace SmsWeb;

/// <summary>Formatting helpers used by pages.</summary>
public static class Fmt
{
    static readonly CultureInfo IN = CultureInfo.GetCultureInfo("en-IN");
    public static readonly string[] Months = CultureInfo.InvariantCulture.DateTimeFormat.AbbreviatedMonthNames[..12];
    public static readonly string[] Channels = ["Cash", "Bank", "bKash", "Nagad", "Card"];
    public static readonly string[] VoidReasons = ["Entered by mistake", "Wrong student", "Wrong amount", "Duplicate entry", "Payment failed / bounced", "Other"];

    public static string Money(decimal? n) => "৳ " + Math.Round(n ?? 0).ToString("#,##0", IN);
    public static string Num(decimal? n) => Math.Round(n ?? 0).ToString("#,##0", IN);
    public static string Month(int m) => m is >= 1 and <= 12 ? Months[m - 1] : "";
    public static string Date(DateTime? d) => d?.ToString("dd MMM yyyy", CultureInfo.InvariantCulture) ?? "";
    public static string DateTime(DateTime? d) => d?.ToString("dd MMM yyyy, hh:mm tt", CultureInfo.InvariantCulture) ?? "";
    public static string Initials(string? n) => string.Concat((n ?? "?").Split(' ', StringSplitOptions.RemoveEmptyEntries).Take(2).Select(x => char.ToUpper(x[0])));

    static readonly string[] Ones = ["", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven", "Twelve", "Thirteen", "Fourteen", "Fifteen", "Sixteen", "Seventeen", "Eighteen", "Nineteen"];
    static readonly string[] Tens = ["", "", "Twenty", "Thirty", "Forty", "Fifty", "Sixty", "Seventy", "Eighty", "Ninety"];
    static string Two(long n) => n < 20 ? Ones[n] : Tens[n / 10] + (n % 10 > 0 ? " " + Ones[n % 10] : "");
    static string Three(long n) => (n >= 100 ? Ones[n / 100] + " Hundred" + (n % 100 > 0 ? " " : "") : "") + (n % 100 > 0 ? Two(n % 100) : "");

    /// <summary>Amount in words, Bangladeshi style (crore / lakh / thousand).</summary>
    public static string Words(decimal amount)
    {
        var n = (long)Math.Round(amount);
        if (n == 0) return "Zero Taka Only";
        var parts = new List<string>();
        if (n >= 10000000) { parts.Add(Three(n / 10000000) + " Crore"); n %= 10000000; }
        if (n >= 100000) { parts.Add(Two(n / 100000) + " Lakh"); n %= 100000; }
        if (n >= 1000) { parts.Add(Two(n / 1000) + " Thousand"); n %= 1000; }
        if (n > 0) parts.Add(Three(n));
        return string.Join(" ", parts) + " Taka Only";
    }

    public static string StatusTone(string? s) => s switch
    {
        "Active" or "Paid" or "Clear" or "Eligible" or "Passed" or "Open" => "success",
        "Promoted" => "teal",
        "Partial" or "Pending" or "Incomplete" => "warning",
        "Due" or "Overdue" or "Blocked" or "Void" or "Voided" or "Reversed" or "Failed" => "danger",
        "Upcoming" => "info",
        "Override" => "violet",
        _ => "secondary"
    };
}
