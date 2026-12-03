-- SWSA MAIN PAGE: intentionally empty starter page
return function(Context)
    local Page = CreatePage(1, "Main")
    local EmptyCard = CreateCard(Page, " ", "")
    EmptyCard.Parent = Page
    EmptyCard.Position = UDim2.fromOffset(10, 10)
    EmptyCard.Size = UDim2.new(1, -20, 0, 64)
end
