# v2.3.9 Priority tests

- Schedule two or more users/pets for the same minute, close app, lock phone. Verify count, notification and sound.
- Tap Mark all taken; reopen History. Every due dose must be Taken once, and the sound must stop.
- Repeat with Skip all doses. Every due dose must be Skipped once.
- Tap Stop sound only. No history status should change.
- Change selected profile, repeat. Alarm must still represent every eligible profile.
- Deny exact-alarm permission and check diagnostics. Failed count must be visible; timing may be delayed.
- Test a large care circle, multi-page PDF, permission prompt, and backup/restore.

---

## v2.3.5 — Persistent notification acceptance test

1. In the sample account, schedule one medicine 2 minutes in the future. Confirm alert permissions and set the alarm switch on.
2. When the reminder fires, allow the Android heads-up banner to retract; swipe down to open the notification shade. The **dose alarm must remain visible** with **Taken**, **Review doses**, and **Dismiss alert**.
3. Open and close the app while leaving the dose unresolved; confirm that the same reminder stays in the notification shade rather than disappearing on re-synchronization.
4. Tap **Review doses** and confirm the app opens the due dose(s); the notification should remain until the dose is recorded or dismissed.
5. Record Taken in the app; confirm that History updates and the notification is removed after sync. Repeat with **Taken** directly on the notification.
6. Test **Dismiss alert** separately. It should remove only the alert, not record Taken or Skipped.
7. Repeat with two humans and a pet due at the same time, then with phone locked and app closed.
8. On Android 14+ the OS may allow dismissing an ongoing notification by swiping. The temporary heads-up pop-up duration cannot be controlled by MediTime.

# MediTime v1.7 — 16-Issue Android Acceptance Checklist

Run on a **physical Android phone** after `flutter analyze` and `flutter test`. For items about scaling, create **25 people, 15 pets, 30+ medicines and 100+ history records**. Keep a separate medication reminder for important doses while testing.

| # | Verify on phone | Expected result |
|---|---|---|
| 1 | Add 25+ people. Open Profiles. | Only six profile cards per page, with fixed page controls. |
| 2 | Schedule a dose for Person A in 3 minutes. Select Person B, close/lock app. | Person A still receives their dose-time Android reminder. |
| 3 | On the last Profiles page, look for Add. | Add profile remains accessible without scrolling to the bottom of all profiles. |
| 4 | Open History with 100+ records. | Ten records per page and Previous/Next controls at the bottom. |
| 5 | In Alerts/Settings, toggle alarm vs notification sound and send both tests. | Separate Android channels and audible alarm chime when enabled and permitted. |
| 6 | Disable and enable reminder preferences; use test buttons and Check Android reminder status. | Tests trigger, settings survive relaunch, permission and scheduled counts are shown. |
| 7 | Add a human and pet photo, save, open Home and switch profiles. | Correct selected profile image is visible in the top-right circle. |
| 8 | Open PDF selection and preview with many profiles/medicines. | Searchable profile selector; report preview stays short. |
| 9 | Create a new medication without selecting the time. | Default schedule is the phone's current local time; explicitly saved times remain unchanged. |
| 10 | Clear app data in a test installation, launch app. | Android notification permission is requested; exact alarm access is requested when supported. |
| 11 | Record Taken, Missed or Skipped for a dose, return to Home. | The recorded slot is no longer among Pending doses. Tab label reads Home. |
| 12 | Export a report with 100+ records; inspect every A4 page. | No clipping, all records included, headers and page numbers appear. |
| 13 | Link Pet A to Human A and Pet B to Human B in Edit Pet. Select each human in Alerts. | Human A shows only Pet A, and Human B only Pet B. Independent pets are individually selectable. |
| 14 | In Profiles > Manage, select three profiles and press Delete. | Confirmation dialog appears; cancellation preserves data; confirmation removes selected profiles only and their medicine/dose records. |
| 15 | Open History > All for 100+ records. | All filters are paginated; no single endless list. |
| 16 | Compare Profiles, Alerts, History, Medications and daily schedule at different screen sizes. | Fixed/limited page sizes, manageable sections, no overflow or inaccessible controls. |

## Additional notification checks

1. In Android Settings, verify MediTime notifications and **Alarms & reminders** access are allowed. Check channel sounds, media/alarm volume, DND, and background battery permissions.
2. Test a dose with the screen locked, app in the background and after a device reboot.
3. Test both a person and a pet while a **different profile is selected**.
4. Schedule the built-in **two-minute background test**, lock the phone and wait for it. On phones without exact-alarm access it may arrive later than two minutes.
5. Reopen the app after changing the phone's time zone. Confirm the due time remains correct for the selected local schedule.
6. Use **Check Android reminder status** to look for blocked permissions or requested alerts exceeding scheduled alerts; with many profiles, the 400 pending limit can reduce coverage.

## Ship criteria

Do not call the release 100% fixed until: `flutter analyze` has no errors, all `flutter test` tests pass, an Android debug/release build succeeds, every item above passes on a physical phone, and both the sound test and real scheduled reminder work with the app closed and locked. This test plan is not an automatic certification.

## v1.8: Alert permission prompt before each login

1. On an Android 13+ device, open **Android Settings > Apps > MediTime > Notifications**, disable alerts, and sign out of MediTime. On the sign-in screen, a **Turn on medication alerts** dialog should open once.
2. Tap **Not now**: the dialog closes and correct account credentials can still sign in. Sign out again while permission remains disabled: the dialog appears again.
3. Tap **Enable alerts**. If Android can show a notification permission prompt, accept it. If **Alarms & reminders** permission is missing, enable it as prompted.
4. If Android refuses to show a system prompt, tap **Open settings**, enable MediTime notifications (and alarm access if applicable), then return to the app. Verify the dialog closes when both permissions become enabled.
5. With both permissions enabled, sign out and return to sign in. **No dialog** should appear.
6. Deny the permission, force-close the app, and relaunch it when signed out. The in-app alert prompt should appear again, even if Android cannot display the native runtime-permission popup.
7. Test with a user whose reminder preferences are disabled: the login permission check must **not silently turn on** those in-app switches.
8. Test on Android 12 and Android 14/15/16 if devices are available: exact-alarm settings behavior depends on Android version and manufacturer.

*The permission prompt is only about Android access; it cannot bypass Do Not Disturb, OS notification-channel settings, device mute, battery restrictions, or guaranteed delivery. Do not rely solely on MediTime for critical medication reminders until device tests pass.*


## v1.9 — Dose recording and History regression test

- [ ] Sign in and add a daily medicine for a person. Open **History → Record Taken / Missed / Skipped**, choose that medication and save **Taken**.
- [ ] Go back to History and verify **All** and **Taken** show the saved record; **Missed** and **Skipped** do not.
- [ ] Open the record, change it to **Missed**. Verify it moves to the Missed filter with no duplicate record.
- [ ] Repeat for **Skipped**, then check the Today/Home **pending dose** behavior.
- [ ] Open the medication's Details screen; verify the **Record Taken / Missed / Skipped** button is visible for daily and weekly medicines.
- [ ] Test multiple scheduled doses in one day and confirm the correct time is saved.
- [ ] Test as-needed medicine logging with a picked date and time.
- [ ] Switch to another human and pet; verify dose records stay with the correct profile.
- [ ] Close and reopen the app; verify the History records persist.
- [ ] Delete a medication while keeping its profile; verify its past records remain visible and included in the PDF.

**Do not uninstall an existing installation to test without backing up its stored data.**


## v2.0 notification action and grouped reminders

- [ ] Single dose at current time: one alarm with a **Taken** action; after tapping, the dose appears as Taken in History.
- [ ] Two doses at the same time for one person: one alarm, **1 profile, 2 doses due**, with **Mark all taken**.
- [ ] Same-time human and pet: one alarm, **1 person and 1 pet**, and both correct medication names if privacy is enabled.
- [ ] Add two humans and three pets at the same time: one alarm with **2 people and 3 pets**; distinct profile count correct.
- [ ] Verify with any other profile selected and the phone locked; data remains profile-specific.
- [ ] Test with app terminated: tap Taken; relaunch; History contains the recorded dose(s).
- [ ] Multiple taps and previously saved Skipped: no duplicate and no overwrite of Skipped.
- [ ] After Taken, no erroneous 60-minute Missed reminder is delivered.
- [ ] Test **Review doses** on a grouped alert when only one dose was actually administered.
- [ ] Listen to custom sound: approximately 30 seconds when Android sound/channel permissions allow.

---

## v2.1 additional acceptance tests

- [ ] From the same person, add a Daily medication with 08:00 and 20:00. Edit its name; verify **both** schedule times persist after app restart.
- [ ] Record a dose under Person A, move the medication to Person B, and verify Person A's history remains under Person A, while Person B gets a new medication entry.
- [ ] Record a Taken dose, change the medication name and dosage, and verify History and the exported PDF still show the **old** name and dosage for that dose.
- [ ] Delete a medication with existing history, open its historical record, change it to Skipped, then reopen the app to verify it remains Skipped.
- [ ] Leave a new scheduled dose unrecorded for >60 minutes. Relaunch MediTime and confirm History contains one Missed entry; verify that repeating relaunch doesn't duplicate it.
- [ ] Tap a single-dose notification **Taken** with the app closed. Reopen History and confirm Taken appears with the right profile and medication.
- [ ] Set two profiles' meds at exactly the same minute. Tap **Review doses** and verify both appear and can be recorded individually (do not accidentally Mark all taken).
- [ ] Edit a medication's scheduled time *after* an earlier dose time has already passed; confirm it doesn't create a false Missed entry for the newly edited schedule.
- [ ] While a background Taken action is pending, edit a medication in the app; verify the medication change and Taken record both survive.
- [ ] Settings → Data & backup: export JSON to Downloads; confirm it exists; restore into the same email after changing records, then verify profiles/photos/medications/history are restored. Confirm that an invalid or wrong-account backup is rejected without modifying data.
- [ ] Verify PDF export with a long dosage/instruction, 100+ history records, and a change of medication name/dosage. Check for overlap/clipping, complete text, and appropriate page breaks in an actual PDF viewer.
- [ ] Check long UI labels, large Android text scaling and the new typography with 50+ profiles.
- [ ] Run `flutter analyze`, `flutter test`, `flutter build apk --release`; capture any errors before installing.
- [ ] Test 30-second sound on a *real Android phone*. If the OS truncates it, do not describe the current alarm as reliably playing for 30 seconds.
- [ ] Check Android reminders after reboot, while locked, after time-zone change, with Do Not Disturb, and after several days of not opening the app.

---

## v2.3 — Simplified navigation and reliability acceptance tests

These checks supplement (not replace) the earlier device tests.

- [ ] Tap the center **Add** tab. A small **Quick actions** sheet should show **Add medication**, **Record dose**, **Add person**, and **Add pet**. Verify each opens the existing correct form, without an extra or duplicated form.
- [ ] Select Profiles, enter a search and change pages. Switch to History and return to Profiles; verify the filter/page is retained. Switching tabs must not create additional care profiles or dose records.
- [ ] Profiles with 30+ users: Add and Manage actions remain visible in the header, and directory lists only six results per page.
- [ ] Home should show only pending doses. Tap a pending dose, choose Taken, and verify it disappears from Home and appears once in History.
- [ ] History dashboard: weekly chart is hidden by default. Tap Show weekly chart to reveal it and Hide weekly chart to collapse. Ensure PDF export, the complete History list and record editing remain available.
- [ ] Alerts: only ONE master reminders switch appears in the overview. Detailed alarm, upcoming/missed, privacy and sound switches should appear in **Reminder and sound settings**, not duplicate in the overview.
- [ ] Alerts with one person and two linked pets: all three can appear in the preview/full list; an unlinked pet or another person's pet must not appear. Switching the selected profile updates the summary.
- [ ] Alerts with 20+ scheduled doses: only three appear in the overview; **View all alert doses** shows six at a time with page controls, including the correct profile labels.
- [ ] Tap **Check phone alert status** and compare Android notification and exact-alarm access to Settings; do not infer delivery from permission alone.
- [ ] At a scheduled dose, leave it unrecorded for over 60 minutes so the app catches up a Missed entry. Tap the original alarm's **Taken** action. Relaunch and confirm the single history entry becomes Taken. Repeating the action must not duplicate it.
- [ ] With a previously Skipped dose, tap Taken on any stale alarm; it must not overwrite the Skipped record. Correct it manually if Taken was intended.
- [ ] Test **Review doses** when the app is open, in the background and fully terminated. Confirm that tapping the notification opens the correct person's or pet's dose list. Test after signing out and logging back in. Android behavior needs on-device verification.
- [ ] Confirm no automatic account data loss after upgrading from v2.2 to v2.3. Use **Settings → Data & backup → Export** before installing or updating; avoid uninstalling the only copy of records.
- [ ] Run `flutter analyze`, `flutter test`, `flutter build apk --release` on Flutter 3.50.1; retain full error logs for any failures. Check the installed version says 2.3.

**Limitations:** Android may truncate a bundled 30-second notification sound. The scheduling queue is finite and can require app resumption to refresh. Automatic missed-dose catch-up requires the app to run or resume. This is not a medically validated alarm device. Do not rely on it as the sole source of critical medication reminders before device tests pass.
