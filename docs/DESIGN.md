# Design

The Android and local Windows interfaces share a design language, not an identical layout. Mobile prioritizes one-glance hardware monitoring with drill-down; desktop makes use of horizontal space to present an overview, historical context, and dense tables without burying data.

Production rendering uses real data from the existing PC Monitor helper, with device-specific unknown values explicitly distinguished from zero. The screenshots and tests use synthetic fixtures, not a real PC.

Since 17.5 both interfaces follow one rule: whatever is shown can be opened, and what opens says which program is responsible first and then the detail. Cards are whole buttons, changes happen at once and can be undone, and a graph names its unit and marks warnings and games.

Since 19 the app has three layouts in one APK, picked by the room there is and not by the kind of device. Usable width is the window, less the 88 wide menu from 900 on, divided by the size of the text. Two columns need 720 usable and 540 high; one column with larger text needs 600 wide and 540 high; everything else is the phone layout. An open keyboard does not count as lost height. In both tablet layouts no text is under 12, rows are at least 48 high and controls at least 44.

With two columns, a list keeps its place on the left and what is chosen opens beside it: tinted, with a teal bar on its left. Questions stay sheets, so ending a program is never one tap away. Nothing is chosen for the person in Programs; Alerts opens the newest one that is still going on and never replaces the one being read. Live readings do not move a scroll position.
