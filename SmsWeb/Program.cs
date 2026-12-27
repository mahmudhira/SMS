using Microsoft.AspNetCore.Authentication.Cookies;
using SmsWeb.Data;
using SmsWeb.Services;

var builder = WebApplication.CreateBuilder(args);

// Two separate sign-ins: staff (admin panel) and students (student portal), each with its own cookie and login page.
builder.Services.AddAuthentication(Auth.Staff)
    .AddCookie(Auth.Staff, o =>
    {
        o.LoginPath = "/Account/Login";
        o.LogoutPath = "/Account/Logout";
        o.AccessDeniedPath = "/Account/Denied";
        o.Cookie.Name = "sms.staff";
        o.ExpireTimeSpan = TimeSpan.FromHours(10);
        o.SlidingExpiration = true;
    })
    .AddCookie(Auth.Student, o =>
    {
        o.LoginPath = "/Student/Login";
        o.LogoutPath = "/Student/Logout";
        o.AccessDeniedPath = "/Student/Login";
        o.Cookie.Name = "sms.student";
        o.ExpireTimeSpan = TimeSpan.FromHours(10);
        o.SlidingExpiration = true;
    });

builder.Services.AddAuthorization(o =>
{
    o.AddPolicy(Auth.Staff, p => p.AddAuthenticationSchemes(Auth.Staff).RequireAuthenticatedUser());
    o.AddPolicy(Auth.Student, p => p.AddAuthenticationSchemes(Auth.Student).RequireAuthenticatedUser());
    o.AddPolicy(Auth.Any, p => p.AddAuthenticationSchemes(Auth.Staff, Auth.Student).RequireAuthenticatedUser());
});

builder.Services.AddRazorPages(o =>
{
    o.Conventions.AuthorizeFolder("/Admin", Auth.Staff);
    o.Conventions.AuthorizeFolder("/Student", Auth.Student);
    o.Conventions.AllowAnonymousToPage("/Student/Login");
    o.Conventions.AuthorizePage("/Receipt", Auth.Any);
});
builder.Services.AddSingleton<Db>();
builder.Services.AddScoped<ResultService>();

var app = builder.Build();

DbInitializer.Run(app.Configuration, app.Environment.ContentRootPath, app.Logger);

if (!app.Environment.IsDevelopment()) app.UseExceptionHandler("/Error");
app.UseStaticFiles();
app.UseRouting();
app.UseAuthentication();
app.UseAuthorization();
app.MapRazorPages();
app.Run();

public static class Auth
{
    public const string Staff = "Staff", Student = "Student", Any = "Any";
}
