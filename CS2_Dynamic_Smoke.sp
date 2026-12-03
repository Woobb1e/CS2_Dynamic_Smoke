#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>

public Plugin myinfo =
{
    name        = "[CS:S v34] CS2 Dynamic Smoke",
    author      = "Woobbie x @kam.moh",
    description = "Simulates CS2 smoke behavior by dispersing and regenerating smoke on HE grenade explosions",
    version     = "1.1.5",
    url         = "https://github.com/Woobb1e/CS2_Smoke"
};

#define TAG "[SMR-HE]"
#define MAX_TRACKED_SMOKES 64
#define INVALID_REF INVALID_ENT_REFERENCE

ConVar gCvarEnabled;
ConVar gCvarRadius;
ConVar gCvarSmokeLife;
ConVar gCvarMinRemaining;
ConVar gCvarRespawnDelay;
ConVar gCvarRegisterDelay;
ConVar gCvarFindDistance;
ConVar gCvarDebug;

int   gSmokeRef[MAX_TRACKED_SMOKES];
float gSmokePos[MAX_TRACKED_SMOKES][3];
float gSmokeSpawnTime[MAX_TRACKED_SMOKES];
bool  gSmokeDone[MAX_TRACKED_SMOKES];

public void OnPluginStart()
{
    gCvarEnabled       = CreateConVar("sm_cs2smoke_enabled", "1", "Enable or disable the plugin", FCVAR_NOTIFY, true, 0.0, true, 1.0);
    gCvarRadius        = CreateConVar("sm_cs2smoke_radius", "260.0", "Blast radius around the HE grenade that clears smoke", FCVAR_NOTIFY, true, 1.0, true, 4096.0);
    gCvarSmokeLife     = CreateConVar("sm_cs2smoke_smoke_life", "18.0", "Expected total smoke lifetime in seconds", FCVAR_NOTIFY, true, 1.0, true, 60.0);
    gCvarMinRemaining  = CreateConVar("sm_cs2smoke_min_remaining", "1.0", "Minimum remaining life (in seconds) for respawned smoke", FCVAR_NOTIFY, true, 0.1, true, 10.0);
    gCvarRespawnDelay  = CreateConVar("sm_cs2smoke_respawn_delay", "1.3", "Delay between first smoke removal and second smoke appearance", FCVAR_NOTIFY, true, 0.0, true, 10.0);
    gCvarRegisterDelay = CreateConVar("sm_cs2smoke_register_delay", "0.20", "Delay before scanning smoke entity after smoke detonate", FCVAR_NOTIFY, true, 0.01, true, 2.0);
    gCvarFindDistance  = CreateConVar("sm_cs2smoke_find_distance", "220.0", "Search distance used to match env_particlesmokegrenade", FCVAR_NOTIFY, true, 1.0, true, 1000.0);
    gCvarDebug         = CreateConVar("sm_cs2smoke_debug", "0", "Enable or disable debug logs", FCVAR_NOTIFY, true, 0.0, true, 1.0);

    AutoExecConfig(true, "CS2_Dynamic_Smoke");

    HookEvent("smokegrenade_detonate", Event_SmokeDetonate, EventHookMode_Post);
    HookEvent("hegrenade_detonate", Event_HEDetonate, EventHookMode_Post);
    HookEvent("round_start", Event_Reset, EventHookMode_PostNoCopy);
    HookEvent("round_end", Event_Reset, EventHookMode_PostNoCopy);

    ResetAll();
}

public void OnMapStart()
{
    ResetAll();
}

public void OnMapEnd()
{
    ResetAll();
}

public Action Event_Reset(Event event, const char[] name, bool dontBroadcast)
{
    ResetAll();
    return Plugin_Continue;
}

void ResetAll()
{
    for (int i = 0; i < MAX_TRACKED_SMOKES; i++)
    {
        gSmokeRef[i] = INVALID_REF;
        gSmokePos[i][0] = 0.0;
        gSmokePos[i][1] = 0.0;
        gSmokePos[i][2] = 0.0;
        gSmokeSpawnTime[i] = 0.0;
        gSmokeDone[i] = false;
    }
}

public Action Event_SmokeDetonate(Event event, const char[] name, bool dontBroadcast)
{
    if (!gCvarEnabled.BoolValue)
        return Plugin_Continue;

    float pos[3];
    pos[0] = event.GetFloat("x");
    pos[1] = event.GetFloat("y");
    pos[2] = event.GetFloat("z");

    DataPack dp = new DataPack();
    dp.WriteFloat(pos[0]);
    dp.WriteFloat(pos[1]);
    dp.WriteFloat(pos[2]);
    CreateTimer(gCvarRegisterDelay.FloatValue, Timer_RegisterSmoke, dp, TIMER_DATA_HNDL_CLOSE | TIMER_FLAG_NO_MAPCHANGE);

    return Plugin_Continue;
}

public Action Timer_RegisterSmoke(Handle timer, DataPack dp)
{
    dp.Reset();

    float pos[3];
    pos[0] = dp.ReadFloat();
    pos[1] = dp.ReadFloat();
    pos[2] = dp.ReadFloat();

    int ent = FindNearestSmoke(pos, gCvarFindDistance.FloatValue);
    if (ent == -1)
        return Plugin_Stop;

    int ref = EntIndexToEntRef(ent);
    int slot = FindSlotByRef(ref);
    if (slot == -1)
        slot = FindFreeSlot();
    if (slot == -1)
        return Plugin_Stop;

    gSmokeRef[slot] = ref;
    gSmokePos[slot][0] = pos[0];
    gSmokePos[slot][1] = pos[1];
    gSmokePos[slot][2] = pos[2];

    float spawnTime = GetGameTime();
    if (HasEntProp(ent, Prop_Send, "m_flSpawnTime"))
        spawnTime = GetEntPropFloat(ent, Prop_Send, "m_flSpawnTime");

    gSmokeSpawnTime[slot] = spawnTime;
    gSmokeDone[slot] = false;

    if (gCvarDebug.BoolValue)
        LogMessage("%s registered smoke ent=%d slot=%d at %.1f %.1f %.1f spawn=%.2f", TAG, ent, slot, pos[0], pos[1], pos[2], spawnTime);

    return Plugin_Stop;
}

public Action Event_HEDetonate(Event event, const char[] name, bool dontBroadcast)
{
    if (!gCvarEnabled.BoolValue)
        return Plugin_Continue;

    float blast[3];
    blast[0] = event.GetFloat("x");
    blast[1] = event.GetFloat("y");
    blast[2] = event.GetFloat("z");

    float radius      = gCvarRadius.FloatValue;
    float smokeLife   = gCvarSmokeLife.FloatValue;
    float minRemain   = gCvarMinRemaining.FloatValue;
    float respawnWait = gCvarRespawnDelay.FloatValue;
    float curTime     = GetGameTime();

    for (int i = 0; i < MAX_TRACKED_SMOKES; i++)
    {
        if (gSmokeRef[i] == INVALID_REF || gSmokeDone[i])
            continue;

        if (GetVectorDistance(blast, gSmokePos[i]) > radius)
            continue;

        int entOld = EntRefToEntIndex(gSmokeRef[i]);
        if (entOld <= 0 || !IsValidEdict(entOld) || !IsValidEntity(entOld))
            continue;

        float elapsed   = curTime - gSmokeSpawnTime[i];
        float remaining = smokeLife - elapsed;

        remaining -= respawnWait;
        if (remaining < minRemain)
            remaining = minRemain;

        AcceptEntityInput(entOld, "Kill");

        DataPack dp = new DataPack();
        dp.WriteCell(i);
        dp.WriteFloat(gSmokePos[i][0]);
        dp.WriteFloat(gSmokePos[i][1]);
        dp.WriteFloat(gSmokePos[i][2]);
        dp.WriteFloat(remaining);
        CreateTimer(respawnWait, Timer_RespawnSmoke, dp, TIMER_DATA_HNDL_CLOSE | TIMER_FLAG_NO_MAPCHANGE);

        gSmokeDone[i] = true;

        if (gCvarDebug.BoolValue)
            LogMessage("%s HE removed first smoke slot=%d old=%d elapsed=%.2f remaining_after_delay=%.2f delay=%.2f",
                       TAG, i, entOld, elapsed, remaining, respawnWait);
    }

    return Plugin_Continue;
}

public Action Timer_RespawnSmoke(Handle timer, DataPack dp)
{
    dp.Reset();

    int slot = dp.ReadCell();
    float pos[3];
    pos[0] = dp.ReadFloat();
    pos[1] = dp.ReadFloat();
    pos[2] = dp.ReadFloat();
    float remaining = dp.ReadFloat();

    int entNew = CreateEntityByName("env_particlesmokegrenade");
    if (entNew == -1 || !IsValidEdict(entNew) || !IsValidEntity(entNew))
        return Plugin_Stop;

    DispatchKeyValue(entNew, "SpawnFlags", "1");
    DispatchSpawn(entNew);
    ActivateEntity(entNew);
    TeleportEntity(entNew, pos, NULL_VECTOR, NULL_VECTOR);
    AcceptEntityInput(entNew, "TurnOn");

    SetupFadeOnRemaining(entNew, remaining);

    if (slot >= 0 && slot < MAX_TRACKED_SMOKES)
    {
        gSmokeRef[slot] = EntIndexToEntRef(entNew);
        gSmokeSpawnTime[slot] = GetGameTime();
        gSmokeDone[slot] = true;
    }

    if (gCvarDebug.BoolValue)
        LogMessage("%s spawned second smoke slot=%d new=%d remaining=%.2f", TAG, slot, entNew, remaining);

    return Plugin_Stop;
}

void SetupFadeOnRemaining(int ent, float remaining)
{
    float spawnTime = GetGameTime();
    if (HasEntProp(ent, Prop_Send, "m_flSpawnTime"))
        spawnTime = GetEntPropFloat(ent, Prop_Send, "m_flSpawnTime");

    float curTime = GetGameTime();
    float rel = curTime - spawnTime;

    SetEntProp(ent, Prop_Send, "m_CurrentStage", 1);
    SetEntPropFloat(ent, Prop_Send, "m_FadeStartTime", rel);
    SetEntPropFloat(ent, Prop_Send, "m_FadeEndTime", rel + remaining);
}

int FindNearestSmoke(const float pos[3], float maxDist)
{
    int bestEnt = -1;
    float bestDist = maxDist;
    float entPos[3];
    char cls[64];

    int maxEntities = GetMaxEntities();
    for (int ent = MaxClients + 1; ent < maxEntities; ent++)
    {
        if (!IsValidEdict(ent) || !IsValidEntity(ent))
            continue;

        GetEdictClassname(ent, cls, sizeof(cls));
        if (!StrEqual(cls, "env_particlesmokegrenade", false))
            continue;

        GetEntPropVector(ent, Prop_Send, "m_vecOrigin", entPos);
        float dist = GetVectorDistance(pos, entPos);
        if (dist < bestDist)
        {
            bestDist = dist;
            bestEnt = ent;
        }
    }

    return bestEnt;
}

int FindSlotByRef(int ref)
{
    for (int i = 0; i < MAX_TRACKED_SMOKES; i++)
    {
        if (gSmokeRef[i] == ref)
            return i;
    }
    return -1;
}

int FindFreeSlot()
{
    for (int i = 0; i < MAX_TRACKED_SMOKES; i++)
    {
        if (gSmokeRef[i] == INVALID_REF && !gSmokeDone[i])
            return i;
    }
    return -1;
}
