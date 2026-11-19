function run_obstruction_batch()
% Obstruction scenario: two scene variants, three closed-loop cases.
%   moved copy (building at (20,18)):  o1_relay_blocked (path=1),
%                                      o3_direct (path=0)
%   clear copy (building deleted):     o2_relay_clear (path=1)
% Each copy's pex was re-parsed by PreScan CLI (pb newer than the copied
% cs), so the compilation sheet is regenerated here (generate_all), then the
% school install is re-applied (idempotent) before the beacon install. Results land in each
% copy's results_obstruction_scenario/.
thisDir=fileparts(mfilename('fullpath'));
base=fileparts(fileparts(thisDir));
run_in_copy(fullfile(base,'CampusObstructionScenario','Demo_V2XPhysics_RoadWorks'), ...
    {'o1_relay_blocked',1; 'o3_direct',0}, 36, 1);
run_in_copy(fullfile(base,'CampusObstructionClear','Demo_V2XPhysics_RoadWorks'), ...
    {'o2_relay_clear',1}, 36, 0);
disp('OBSTR_BATCH_DONE');
end

function run_in_copy(d,cases,stopTime,obstrOn)
% obstrOn gates the channel's Liang-Barsky LOS test (SchoolObstrOn):
% 1 for the moved copy (building present), 0 for the clear copy (pex
% building deleted). Setting it per run keeps the two copies' only intended
% difference in the channel, matching each copy's pex.
% stopTime=36 s: at the default 40 s the compliant/recovered ego reaches
% x~500 m and would overrun the parked scenery Toyota at (484,-1.75);
% 36 s keeps every case short of it (xend<~460) while still covering the
% full zone entry/exit and recovery.
cd(d);
if bdIsLoaded('Demo_V2XPhysics_RoadWorks_cs')
    close_system('Demo_V2XPhysics_RoadWorks_cs',0);
end
load_system('Demo_V2XPhysics_RoadWorks_cs');
generate_all('Demo_V2XPhysics_RoadWorks_cs');
close_system('Demo_V2XPhysics_RoadWorks_cs',0);
install_school_scenario();
install_obstruction_scenario();
for k=1:size(cases,1)
    run_obstruction_case(d,cases{k,1},cases{k,2},stopTime,obstrOn);
end
verify_obstruction_results();
end
