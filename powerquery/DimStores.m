let
    Source = Csv.Document(File.Contents("data\stores.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Kept = Table.SelectColumns(Promoted, {"id","name","location"}),
    Renamed = Table.RenameColumns(Kept, {{"id","StoreID"},{"name","Store Name"},{"location","Store"}}),
    Typed = Table.TransformColumnTypes(Renamed, {{"StoreID",type text},{"Store Name",type text},{"Store",type text}}),
    Sorted  = Table.Sort(Typed, {{"StoreID", Order.Ascending}}),
    Indexed = Table.AddIndexColumn(Sorted, "Index", 1, 1, Int64.Type),
    Anon    = Table.AddColumn(Indexed, "StoreAnon", each "Branch " & Text.From([Index]), type text),
    Cleaned = Table.RemoveColumns(Anon, {"Store","Store Name","Index"}),
    Final   = Table.RenameColumns(Cleaned, {{"StoreAnon","Store"}})
in
    Final