-- SPDX-License-Identifier: GPL-2.0-only
on run commandsToRun
    if (count of commandsToRun) is not 7 then error "Expected seven research prompts."
    tell application id "com.googlecode.iterm2"
        -- The new window already has tab one. Never target a frontmost user session.
        set researchWindow to (create window with default profile)
        set researchTabs to {current tab of researchWindow}
        repeat 6 times
            tell researchWindow to set newResearchTab to (create tab with default profile)
            set end of researchTabs to newResearchTab
        end repeat
        repeat with n from 1 to 7
            set researchTab to item n of researchTabs
            set taskCommand to item n of commandsToRun
            tell current session of researchTab to write text taskCommand
        end repeat
        activate
    end tell
end run
