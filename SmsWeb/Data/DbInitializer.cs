using System.Text.RegularExpressions;
using Microsoft.Data.SqlClient;

namespace SmsWeb.Data;

/// <summary>
/// Creates the database on first run and runs Database/*.sql in order.
/// On later runs the procedures are re-applied and newer tables are added, so an existing database is upgraded in place.
/// </summary>
public static class DbInitializer
{
    public static void Run(IConfiguration config, string contentRoot, ILogger log)
    {
        var cs = new SqlConnectionStringBuilder(config.GetConnectionString("Sms"));
        var dbName = cs.InitialCatalog;
        var master = new SqlConnectionStringBuilder(cs.ConnectionString) { InitialCatalog = "master" };
        var dir = Path.Combine(contentRoot, "Database");

        bool exists;
        using (var c = new SqlConnection(master.ConnectionString))
        {
            c.Open();
            using var cmd = new SqlCommand("SELECT DB_ID(@n)", c);
            cmd.Parameters.AddWithValue("@n", dbName);
            exists = cmd.ExecuteScalar() is not DBNull and not null;
            if (!exists)
            {
                log.LogInformation("Creating database {Db}…", dbName);
                using var create = new SqlCommand($"CREATE DATABASE [{dbName}]", c);
                create.ExecuteNonQuery();
            }
        }

        // 04 adds the newer tables (idempotent), 05 their procedures, 06 seeds them only while empty.
        var files = exists
            ? new[] { "04_Modules.sql", "02_Procedures.sql", "05_ModuleProcedures.sql", "06_ModuleSeed.sql" }
            : new[] { "01_Schema.sql", "04_Modules.sql", "02_Procedures.sql", "05_ModuleProcedures.sql", "03_Seed.sql", "06_ModuleSeed.sql" };
        using var conn = new SqlConnection(cs.ConnectionString);
        conn.Open();
        foreach (var f in files)
        {
            var sql = File.ReadAllText(Path.Combine(dir, f));
            foreach (var batch in Regex.Split(sql, @"^\s*GO\s*$", RegexOptions.Multiline | RegexOptions.IgnoreCase))
            {
                if (string.IsNullOrWhiteSpace(batch)) continue;
                using var cmd = new SqlCommand(batch, conn) { CommandTimeout = 300 };
                cmd.ExecuteNonQuery();
            }
            log.LogInformation("Applied {File}", f);
        }
    }
}
