# Missed quiz questions bring matching cards' reviews forward

Supersedes [ADR 0002](0002-quizzes-do-not-affect-card-scheduling.md).

When a quiz ends, each missed question is compared with the deck's cards by their words. If exactly one card is a clear match, its due date moves up to now, so it comes up in the next review. Nothing else on the card changes: repetitions, interval and ease stay as they were.

ADR 0002 ruled this out because a wrong guess would corrupt schedules. Moving only the due date removes that risk. The worst a wrong match can do is show one card early, and answering it sets the schedule as usual.

## Consequences

- Correct answers change nothing. Recognizing one of four choices is weaker evidence than recalling a card.
- Cards that have never been studied are left alone, because they're already waiting in the queue.
- Many missed questions will match no card. The results screen lists every missed question with its answer either way.
- Recording the card on each generated question would be more precise, but it would change how quizzes are generated and stored, and wouldn't help quizzes people already have.
