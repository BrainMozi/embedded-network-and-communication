function [accel, vTarget, phase, gap, ttc] = campus_corridor_control( ...
    egoX, egoV, egoLane, leadX, leadV, leadLane, denmValid, causeCode, ...
    inSchoolZone, roadsideValid, postedLimitKmh, prevAccel, dt)
% CAMPUS_CORRIDOR_CONTROL  Unified corridor speed / V2V fault / braking controller.
% Inputs use metres, seconds, m/s. phase: 0 cruise, 1 school,
% 2 fault warning, 3 protective braking. Intended for a Simulink
% MATLAB Function block; prevAccel is fed back through a Unit Delay.
% Received DENM.valid must be used; do not infer receipt from actor pose.
%
% Road geometry / lane information is supplied by the PreScan scene.
% Keep this function free of workspace state for reproducible comparisons.

speedLimit = 60 / 3.6;
phase = 0;
if inSchoolZone
    speedLimit = 29.8 / 3.6; % 0.2 km/h compliance margin under sampled control
    if roadsideValid && postedLimitKmh > 0
        speedLimit = min(speedLimit, postedLimitKmh / 3.6);
    end
    phase = 1;
end

% Bumper-to-bumper distance, as opposed to the actor-centre distance.
leadLength = 4.5;
gap = leadX - egoX - leadLength;
closing = max(egoV - leadV, 0);
ttc = 1e6;
if closing > 0.05 && gap > 0
    ttc = gap / closing;
elseif gap <= 0
    ttc = 0;
end

sameLane = abs(egoLane - leadLane) < 0.5;
faultAhead = denmValid && causeCode == 91 && sameLane && gap > -leadLength;
aComfort = 2.5;     % m/s^2, comfortable deceleration
maxBrake = 6.0;     % m/s^2, emergency braking magnitude
reactionTime = 0.35;
standstillGap = 5.0;
vTarget = speedLimit;

if faultAhead
    % Safe-speed envelope includes reaction distance and lead-car speed.
    usable = max(gap - standstillGap - egoV * reactionTime, 0);
    safeSpeed = sqrt(max(leadV, 0)^2 + 2 * aComfort * usable);
    vTarget = min(vTarget, safeSpeed);
    phase = 2;
end

% Tracking command; non-emergency transitions are jerk-limited.
aDesired = min(max(0.8 * (vTarget - egoV), -aComfort), 1.8);
jerk = 1.8;
accel = min(max(aDesired, prevAccel - jerk * dt), prevAccel + jerk * dt);

if faultAhead
    requiredDistance = egoV * reactionTime + ...
        max(egoV^2 - max(leadV, 0)^2, 0) / (2 * maxBrake) + standstillGap;
    if gap <= requiredDistance || ttc < 2.0
        % Safety overrides comfort: do not jerk-limit an emergency stop.
        accel = -maxBrake;
        vTarget = 0;
        phase = 3;
    end
end
end
