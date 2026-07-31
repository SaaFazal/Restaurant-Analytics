let
    Source = Csv.Document(File.Contents("data\suppliers.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Kept = Table.SelectColumns(Promoted, {"id","name","is_active"}),
    Renamed = Table.RenameColumns(Kept, {{"id","SupplierID"},{"name","Supplier Name"},{"is_active","Is Active"}}),
    Typed = Table.TransformColumnTypes(Renamed, {{"SupplierID",type text},{"Supplier Name",type text},{"Is Active",type logical}}),
    Sorted  = Table.Sort(Typed, {{"SupplierID", Order.Ascending}}),
    Indexed = Table.AddIndexColumn(Sorted, "Index", 1, 1, Int64.Type),
    Anon    = Table.AddColumn(Indexed, "SupplierAnon", each "Supplier " & Text.From([Index]), type text),
    Cleaned = Table.RemoveColumns(Anon, {"Supplier Name","Index"}),
    Final   = Table.RenameColumns(Cleaned, {{"SupplierAnon","Supplier Name"}})
in
    Final