-- Nothing outlives its 24 hours by more than a quarter of an hour. (It cannot
-- be read any more the moment it runs out; see the policy on events.)
create extension if not exists pg_cron;
select cron.schedule('device-bridge-cleanup', '*/15 * * * *', 'select private.purge()');
