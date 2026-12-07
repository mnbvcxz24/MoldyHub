-- SFA EVENT PAGE
return function(Context)
    local Page = CreatePage(1, "Event")
    local EventCard = CreateCard(Page, "Events", "Event features will be added here.")
    EventCard.Position = UDim2.fromOffset(10, 10)
    EventCard.Size = UDim2.new(1, -20, 0, 64)
end
