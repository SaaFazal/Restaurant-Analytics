let
    Source = Csv.Document(File.Contents("datattendance.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Kept = Table.SelectColumns(Promoted, {"user_id","store_id","clock_in","clock_out","total_hours"}),
    Renamed = Table.RenameColumns(Kept, {{"user_id","UserID"},{"store_id","StoreID"},{"clock_in","Clock In"},{"clock_out","Clock Out"},{"total_hours","Total Hours"}}),
    Typed = Table.TransformColumnTypes(Renamed, {{"UserID",type text},{"StoreID",type text},{"Clock In",type datetime},{"Clock Out",type datetime},{"Total Hours",type number}}),
    AttDate = Table.AddColumn(Typed, "Attendance Date", each DateTime.Date([Clock In]), type date)
in
    AttDate