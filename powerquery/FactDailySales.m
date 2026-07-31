let
    Source = Csv.Document(File.Contents("data\daily_sales.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Kept = Table.SelectColumns(Promoted, {"store_id","sale_date","channel","brand","amount"}),
    Renamed = Table.RenameColumns(Kept, {{"store_id","StoreID"},{"sale_date","Sale Date"},{"channel","Channel"},{"brand","Brand"},{"amount","Amount"}}),
    Typed = Table.TransformColumnTypes(Renamed, {{"StoreID",type text},{"Sale Date",type date},{"Channel",type text},{"Brand",type text},{"Amount",Currency.Type}}),
    ChannelType = Table.AddColumn(Typed, "Channel Type",
        each if [Channel]="card" then "In-store"
        else if [Channel]="cash" then "In-store"
        else if [Channel]="pos" then "In-store"
        else "Delivery", type text)
in
    ChannelType