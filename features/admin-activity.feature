Feature: Activity dashboard
  As a GDS admin
  I want to see what users have been doing across Whitehall
  So that I can investigate problems, and answer questions about who changed what, and when

  - Only GDS admins can see the activity dashboard
  - It lists what has happened, most recent first: editions being created and updated (including being
    published, withdrawn and so on), editorial remarks being added, and content being republished
  - It can be filtered by the email address of a user, the type of activity and a range of dates
  - Access limited editions are linked to, but their titles are not shown

  Scenario: Other users cannot see or use the activity dashboard
    Given I am a GDS editor
    When I visit the admin dashboard
    Then I should not see "Activity" in the main navigation
    When I try to visit the activity dashboard directly
    Then I am told I do not have permissions to access this page

  Scenario: Seeing what has happened
    Given I am a GDS admin
    And a submitted publication "Beard tax" exists
    And another user called "Janice" with email address "janice@example.com" exists
    And "Janice" has added an editorial remark to the publication "Beard tax"
    When I publish the publication "Beard tax"
    And I go to the activity dashboard
    Then I can see the activity "Updated (published)" by me on the publication "Beard tax"
    And I can see the activity "Added editorial remark" by "janice@example.com" on the publication "Beard tax"

  Scenario: Filtering by user
    Given I am a GDS admin
    And another user called "Janice" with email address "janice@example.com" exists
    And "Janice" has added an editorial remark to the publication "Beard tax"
    And I have added an editorial remark to the publication "Moustache grooming"
    When I go to the activity dashboard
    And I filter the activity by the user "janice@example.com"
    Then I can see the activity "Added editorial remark" by "janice@example.com" on the publication "Beard tax"
    And I should not see any activity on the publication "Moustache grooming"

  Scenario: Filtering by the type of activity
    Given I am a GDS admin
    And a submitted publication "Beard tax" exists
    And I have added an editorial remark to the publication "Moustache grooming"
    When I publish the publication "Beard tax"
    And I go to the activity dashboard
    And I filter the activity by "Published"
    Then I can see the activity "Updated (published)" by me on the publication "Beard tax"
    And I should not see the activity "Added editorial remark"

  Scenario: Filtering by a range of dates
    Given I am a GDS admin
    And another user called "Janice" with email address "janice@example.com" exists
    And "Janice" added an editorial remark to the publication "Beard tax" on 10/11/2026
    And "Janice" added an editorial remark to the publication "Moustache grooming" on 20/11/2026
    When I go to the activity dashboard
    And I filter the activity from "01/11/2026" to "15/11/2026"
    Then I can see the activity "Added editorial remark" by "janice@example.com" on the publication "Beard tax"
    And I should not see any activity on the publication "Moustache grooming"

  Scenario: Access limited editions are linked to, but not named
    Given I am a GDS admin
    And an access limited publication "Merger plans" exists
    And I have added an editorial remark to the access limited publication
    When I go to the activity dashboard
    Then I can see the activity "Added editorial remark" by me on the access limited publication, without its title

  Scenario: Browsing older activity
    Given I am a GDS admin
    And another user called "Janice" with email address "janice@example.com" exists
    And "Janice" has added 51 editorial remarks to the publication "Beard tax"
    When I go to the activity dashboard
    And I filter the activity by the user "janice@example.com"
    Then I can see 50 activities
    When I choose "Older activity"
    Then I can see 1 activity
    And I cannot choose to see older activity
