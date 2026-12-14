-- Preserva o gatilho ensure_rls em projetos que já o possuem.
do $$
begin
    if exists (select 1 from pg_event_trigger where evtname = 'ensure_rls'
        and evtfoid = to_regprocedure('public.rls_auto_enable()')) then
        revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
    end if;
end $$;
