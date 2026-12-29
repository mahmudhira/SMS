using System.Net;
using Microsoft.AspNetCore.Html;

namespace SmsWeb;

/// <summary>Small HTML snippets shared by pages (same look as the prototype).</summary>
public static class Ui
{
    static readonly string[] Palette = ["#1E3A8A", "#0D9488", "#7C3AED", "#DB2777", "#EA580C", "#0284C7", "#16A34A", "#9333EA", "#B45309"];
    static string E(string? s) => WebUtility.HtmlEncode(s ?? "");

    /// <summary>A photo, or the coloured initials when there is none (or the file is missing).</summary>
    public static IHtmlContent Avatar(string? name, int size = 36, string? photo = null)
    {
        uint h = 0;
        foreach (var c in name ?? "") h = unchecked(h * 31 + c);
        var initials = $"<span class=\"avatar\" style=\"width:{size}px;height:{size}px;background:{Palette[h % Palette.Length]};font-size:{Math.Round(size * 0.38)}px{(string.IsNullOrEmpty(photo) ? "" : ";display:none")}\">{E(Fmt.Initials(name))}</span>";
        if (string.IsNullOrEmpty(photo)) return new HtmlString(initials);
        return new HtmlString($"<img src=\"{E(photo)}\" class=\"avatar\" style=\"width:{size}px;height:{size}px;object-fit:cover\" alt=\"{E(name)}\" onerror=\"this.style.display='none';this.nextElementSibling.style.display=''\">{initials}");
    }

    /// <summary>HttpContext.Items key of the signed-in user's own photo (staff record or student), set by AppPage.</summary>
    public const string MyPhotoKey = "myPhoto";
    public static string? MyPhoto(HttpContext ctx) => ctx.Items[MyPhotoKey] as string;

    public static IHtmlContent Person(string? name, string? sub, string? photo = null) =>
        new HtmlString($"<div class=\"person\">{Avatar(name, 34, photo)}<div><div class=\"nm\">{E(name)}</div><div class=\"sub\">{E(sub)}</div></div></div>");

    /// <summary>Template month picker: 12 toggle buttons (values 1–12).</summary>
    public static IHtmlContent MonthGrid(string name, IEnumerable<int>? selected, bool disabled = false, bool cols4 = false, string? idPrefix = null)
    {
        var sel = selected?.ToHashSet() ?? [];
        var id = idPrefix ?? name;
        var sb = new System.Text.StringBuilder($"<div class=\"month-grid {(cols4 ? "cols-4" : "")}\">");
        for (int m = 1; m <= 12; m++)
            sb.Append($"<input type=\"checkbox\" class=\"btn-check\" id=\"{id}-{m}\" name=\"{name}\" value=\"{m}\" {(sel.Contains(m) ? "checked" : "")} {(disabled ? "disabled" : "")} autocomplete=\"off\"><label class=\"btn\" for=\"{id}-{m}\">{Fmt.Month(m)}</label>");
        return new HtmlString(sb.Append("</div>").ToString());
    }

    public static readonly Dictionary<string, (string Label, string Tone, string Icon, string Cls)> FeeTypes = new()
    {
        ["onetime"] = ("One-time", "primary", "bi-1-circle", "ic-blue"),
        ["monthly"] = ("Monthly", "teal", "bi-calendar-month", "ic-teal"),
        ["periodic"] = ("Periodic", "violet", "bi-calendar-range", "ic-violet"),
        ["adhoc"] = ("Adhoc", "warning", "bi-lightning-charge", "ic-amber"),
    };
    public static string FeeTypeKey(string? t) => t switch { "OneTime" => "onetime", "Periodic" => "periodic", "Adhoc" => "adhoc", _ => "monthly" };
    public static IHtmlContent FeeTypeBadge(string? t) { var m = FeeTypes[FeeTypeKey(t)]; return Badge(m.Label, m.Tone); }
    /// <summary>A small "manage" button beside a dropdown that opens App.listManager (Settings lists). Shown only to users who may open Settings.</summary>
    public static IHtmlContent ListButton(HttpContext ctx, string kind, string select, string title, string valueBy = "name", int max = 60, string? note = null, string used = "used")
    {
        if (!Menu.Can(ctx, "settings")) return HtmlString.Empty;
        return new HtmlString($"<button type=\"button\" class=\"btn btn-link btn-sm p-0 ms-2 list-btn\" data-list-manager=\"{E(kind)}\" data-list-select=\"{E(select)}\" data-list-title=\"{E(title)}\" data-list-value=\"{E(valueBy)}\" data-list-max=\"{max}\" data-list-used=\"{E(used)}\" data-list-note=\"{E(note)}\" title=\"{E(title)}\"><i class=\"bi bi-gear\"></i> Manage</button>");
    }

    public static IHtmlContent SourceBadge(string? src) => Badge(src, src switch { "Component" => "warning", "Student" => "violet", "Class + Category" => "info", "Category" => "primary", "Class Default" => "teal", "Not set" => "danger", _ => "secondary" });

    public static IHtmlContent Badge(string? text, string tone) => new HtmlString($"<span class=\"badge bs-{tone}\">{E(text)}</span>");
    public static IHtmlContent Status(string? s) => Badge(s, Fmt.StatusTone(s));

    /// <summary>The logo uploaded in Settings (set on every request); null = the built-in logo.</summary>
    public static string? CustomLogo { get; set; }
    /// <summary>URL of the school logo: the uploaded one, else the built-in small (160 px) or large (512 px) file.</summary>
    public static string LogoSrc(bool large = true) => CustomLogo ?? (large ? "/img/logo-512.webp" : "/img/logo-160.webp");

    public static IHtmlContent Logo(string basePath, int size = 40, string cls = "") =>
        new HtmlString($"<img src=\"{E(LogoSrc(size > 90))}\" alt=\"School logo\" class=\"school-logo {cls}\" width=\"{size}\" height=\"{size}\">");

    public static IHtmlContent Kpi(string icon, string tone, string label, string value, string? sub = null, string col = "col-6 col-xl-3") =>
        new HtmlString($"<div class=\"{col}\"><div class=\"card h-100\"><div class=\"card-body kpi\"><div class=\"kpi-icon ic-{tone}\"><i class=\"bi {icon}\"></i></div><div><div class=\"kpi-label\">{E(label)}</div><div class=\"kpi-value\">{E(value)}</div>{(sub != null ? $"<div class=\"kpi-sub\">{E(sub)}</div>" : "")}</div></div></div></div>");

    public static readonly Dictionary<string, (string Label, string Tone)> Att = new()
    {
        ["P"] = ("Present", "success"), ["L"] = ("Late", "warning"), ["A"] = ("Absent", "danger"), ["V"] = ("Leave", "info")
    };
    public static IHtmlContent AttBadge(string? s) => s != null && Att.TryGetValue(s, out var a) ? Badge(a.Label, a.Tone) : Badge("Not taken", "secondary");
    public static bool IsWeekend(DateTime d) => !SmsWeb.Data.Week.IsSchoolDay(d);
    public static string HolidayClass(string? type) => type switch { "Religious" => "t-religious", "School vacation" => "t-vacation", "Exam break" => "t-exam", "Other" => "t-other", _ => "" };

    /// <summary>Month calendar (week starts Saturday; weekends follow the school days setting). The cell callback returns extra classes, a tooltip and inner HTML.</summary>
    public static IHtmlContent Calendar(int year, int month, Func<DateTime, (string Cls, string Title, string Html)> cell)
    {
        var first = new DateTime(year, month, 1);
        string[] names = ["Sat", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri"];
        var lead = ((int)first.DayOfWeek + 1) % 7;          // Saturday = 0
        var sb = new System.Text.StringBuilder("<div class=\"cal\"><div class=\"cal-head\">");
        for (var i = 0; i < 7; i++) sb.Append($"<div class=\"{(i is 0 or 6 ? "we" : "")}\">{names[i]}</div>");
        sb.Append("</div><div class=\"cal-grid\">");
        for (var i = 0; i < lead; i++) sb.Append("<div class=\"cal-cell empty\"></div>");
        for (var d = 1; d <= DateTime.DaysInMonth(year, month); d++)
        {
            var day = new DateTime(year, month, d);
            var (cls, title, html) = cell(day);
            sb.Append($"<div class=\"cal-cell {cls} {(day == DateTime.Today ? "today" : "")}\" data-date=\"{day:yyyy-MM-dd}\" title=\"{E(title)}\"><div class=\"cal-d\">{d}</div>{html}</div>");
        }
        return new HtmlString(sb.Append("</div></div>").ToString());
    }

    /// <summary>Month calendar of one person's attendance with holidays and weekends.</summary>
    public static IHtmlContent AttCalendar(int year, int month, IEnumerable<SmsWeb.Data.AttDay> days, IEnumerable<SmsWeb.Data.Holiday> holidays, bool showTime = false)
    {
        var att = days.ToDictionary(d => d.AttDate.Date);
        var hol = holidays.ToDictionary(h => h.HolidayDate.Date);
        return Calendar(year, month, d =>
        {
            if (hol.TryGetValue(d, out var h)) return ("holiday", h.Title, $"<span class=\"cal-tag {HolidayClass(h.HolidayType)}\">{E(h.Title)}</span>");
            if (IsWeekend(d)) return ("weekend", "Weekend", "");
            if (!att.TryGetValue(d, out var a)) return ("", "", "");
            var time = showTime && a.InTime != null ? a.InTime.Value.ToString(@"hh\:mm") : null;
            return ("", Att[a.Status].Label + (time != null ? " · " + time : ""),
                $"<span class=\"cal-att {a.Status}\">{a.Status}</span>" + (time != null ? $"<div class=\"small text-muted mt-3\">{time}</div>" : ""));
        });
    }
}
