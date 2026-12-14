# Half Baked Grocery

This V3 street stop shares the existing SHOP_BODEGA doors, player and camera. It uses the original narrow lot, with the register and a short counter return on the left, produce on the pavement, provisions by the right window and the icebox at the back. The hanging balance replaces the fixed scale in this showcase. The campaign geometry stays intact.

## Playing

Walk in through the double doors and look at a character or object. E, click or controller A uses the displayed interaction. At the counter choose with A/D or the D-pad and confirm with E or controller A. Q or controller B steps away. Sort three deliveries by matching the printed item to a shelf. The daily order follows the local calendar day. Steer WYRM-STACK with WASD or the D-pad and pulse with E or controller A. A crash offers a replay.

The sealed quart and feather duster are on opposite sides of the aisle. Q or controller B puts down a held item. Leave the shop to reset them. Take the duster to the broom or ask Gus where to search. The telephone and ice slip point back to the ledger.

The drawer, steam and catching the bottles in conversation can trigger a brief floor view with a 20-degree roll. Q, Escape or controller B ends the fall early. Sleep builds faster in the back aisle. Use F or controller Y to clear the eyelids and dream effects. The rolling train shadow repeats every 45 seconds in the shop.

## Verification

Use grocery_probe.gd with the isolated showcase QA launcher and ORISON_SHOWCASE_QA set to a fresh writable capture directory. The probe produces grocery.json, individual JPEGs and SHOWCASE CHECK log lines. It stages the approaches, sends keyboard and simulated controller events, and advances selected internal timers to reach specific visual states. It uses the real route for the exits. Review the frames for contact, occlusion and the legibility of the ledger. A passing run does not judge music balance, camera comfort, real controller feel or a full walking route from the roof.
