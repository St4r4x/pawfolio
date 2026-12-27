-- The chronic conditions a pet lives with, next to its allergies: whoever treats or keeps it
-- needs to know. In the words of the owner, as the vet gave them.
alter table public.pets add column conditions text;
