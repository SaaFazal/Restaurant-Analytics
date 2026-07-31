let
    Source = Csv.Document(File.Contents("data\inventory_items.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Kept = Table.SelectColumns(Promoted, {"store_id","supplier_id","name","category","unit","quantity","buy_price"}),
    Renamed = Table.RenameColumns(Kept, {{"store_id","StoreID"},{"supplier_id","SupplierID"},{"name","Item Name"},{"category","Category"},{"unit","Unit"},{"quantity","Quantity"},{"buy_price","Buy Price"}}),
    Typed = Table.TransformColumnTypes(Renamed, {{"StoreID",type text},{"SupplierID",type text},{"Item Name",type text},{"Category",type text},{"Unit",type text},{"Quantity",type number},{"Buy Price",Currency.Type}})
in
    Typed