if (!global.vh_ok)
    exit;
try
{
    vh_step(st);
}
catch (_e)
{
    vh_err(_e, "step");
}
