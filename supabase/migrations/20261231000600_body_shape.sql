-- What its owner sees from above, and feels along its ribs: a pound of fat doesn't show on the
-- scales of a pet whose right weight nobody knows. Not limited to a list here: the app has
-- their names, and shows nothing for one it doesn't know.
alter table public.pets
  add column body_shape text,
  add column body_shape_on date,
  add constraint pets_body_shape_check check ((body_shape is null) = (body_shape_on is null));
