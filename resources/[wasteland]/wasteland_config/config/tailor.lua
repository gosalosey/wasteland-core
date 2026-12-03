-- Tailors: NPCs where players restyle the clothes they are wearing (other
-- colours and cuts of the same kind of piece) for cash. Nothing new is
-- added: only pieces already worn can be changed.
--   price     cash per piece changed (a top with its undershirt and arms
--             counts as one piece)
--   coords    where the tailor stands (x, y, z as /coords shows them, heading)
return {
    price = 25,
    model = 's_f_y_shop_mid',
    blip = { sprite = 73, color = 25, label = 'Tailor' },
    greet = { "Hi hon. Let's get you looking less like a walker.", "Torn up again? Sit still, this won't take long.", 'New look, same you. What are we changing?' },
    shops = {
        { label = 'Airfield Tailor', coords = { x = 1750.11, y = 3260.48, z = 41.29, heading = 30.0 } },
        { label = 'Yellow Jack Tailor', coords = { x = 1994.65, y = 3062.46, z = 47.04, heading = 30.0 } },
        { label = 'Mirror Park Tailor', coords = { x = 963.47, y = -203.17, z = 73.07, heading = 30.0 } },
    },
}
