let
    Source = Csv.Document(File.Contents("data\profiles.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Kept = Table.SelectColumns(Promoted, {"id","full_name","rank"}),
    Renamed = Table.RenameColumns(Kept, {{"id","UserID"},{"full_name","Staff Name"},{"rank","Rank"}}),
    Typed = Table.TransformColumnTypes(Renamed, {{"UserID",type text},{"Rank",Int64.Type}}),
    Indexed = Table.AddIndexColumn(Typed, "Index", 1, 1, Int64.Type),
    Anon = Table.AddColumn(Indexed, "AnonName", each "Staff " & Text.From([Index]), type text),
    Cleaned = Table.RemoveColumns(Anon, {"Staff Name","Index"}),
    Final = Table.RenameColumns(Cleaned, {{"AnonName","Staff Name"}})
in
    Final