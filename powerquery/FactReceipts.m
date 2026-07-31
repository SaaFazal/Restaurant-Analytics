let
    Source = Csv.Document(File.Contents("data\receipts.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Kept = Table.SelectColumns(Promoted, {"store_id","user_id","supplier_id","total_amount","tax_amount","date","payment_method"}),
    Renamed = Table.RenameColumns(Kept, {{"store_id","StoreID"},{"user_id","UserID"},{"supplier_id","SupplierID"},{"total_amount","Total Amount"},{"tax_amount","Tax Amount"},{"date","Receipt Date"},{"payment_method","Payment Method"}}),
    Typed = Table.TransformColumnTypes(Renamed, {{"StoreID",type text},{"UserID",type text},{"SupplierID",type text},{"Total Amount",Currency.Type},{"Tax Amount",Currency.Type},{"Receipt Date",type date},{"Payment Method",type text}})
in
    Typed