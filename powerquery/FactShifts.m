let
    Source = Csv.Document(File.Contents("data\shifts.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Kept = Table.SelectColumns(Promoted, {"user_id","store_id","shift_date","start_time","end_time"}),
    Renamed = Table.RenameColumns(Kept, {{"user_id","UserID"},{"store_id","StoreID"},{"shift_date","Shift Date"},{"start_time","Start Time"},{"end_time","End Time"}}),
    Typed = Table.TransformColumnTypes(Renamed, {{"UserID",type text},{"StoreID",type text},{"Shift Date",type date},{"Start Time",type time},{"End Time",type time}})
in
    Typed