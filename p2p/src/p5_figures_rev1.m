function files = p5_figures_rev1(out, folder)
%P5_FIGURES_REV1 Part 5's figures, V1 to V7, from part5_zone_visuals_rev1's results.
%   files = P5_FIGURES_REV1(out, folder) writes one PNG per figure and returns
%   their paths. out can be load(part5_results.mat). Every number in a title
%   is computed here from out. V5 (back-lobe models) isn't part of this step.
%   V6 shows real locations.
%
%   Built-ins: imagesc, scatter, stairs, prctile, tiledlayout, geoscatter,
%   geobasemap, exportgraphics. polarplot was considered for V1: it can't
%   draw a filled map.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    out (1, 1) struct
    folder (1, 1) string {mustBeFolder}
end
R = out.receivers;
s = out.summary;
who = sprintf("%d receivers", s.receivers);
if s.receivers < s.receivers_in_run
    who = sprintf("%d of %d receivers (run not finished)", s.receivers, s.receivers_in_run);
end
accent = [0.80 0.33 0.00];
gray = [0.55 0.55 0.55];
files = strings(0, 1);

% V1
f = page([900 840]);
ax = axes(f);
draw_stack(ax, out.stack, 200);
title(ax, sprintf("100 km out, %.0f%% of receivers exceed within 3 degrees of the main beam, and %.0f%% straight behind", ...
    100*s.share_front_100km, 100*s.share_behind_100km));
subtitle(ax, ["Share of receivers whose threshold is exceeded, each turned so its own antenna points up", who]);
cb = colorbar(ax);
cb.Label.String = "Share of receivers (%)";
files(end + 1) = finish(f, folder, "V1_stack", "A share of receivers, not a chance of interference at a real place. White: no exceedance, or too few receivers simulated.");

% V2
f = page([900 840]);
ax = axes(f);
hold(ax, "on")
flagged = ~isnan(R.review_order);
top = 1.05*max([R.front_km; R.back_km; 1], [], "omitnan");
plot(ax, [0 top], [0 top], "-", Color=[0.75 0.75 0.75], HandleVisibility="off");
scatter(ax, R.front_km(~flagged), R.back_km(~flagged), 22, gray, "filled", MarkerFaceAlpha=0.5, DisplayName="No flag");
if any(flagged)
    scatter(ax, R.front_km(flagged), R.back_km(flagged), 46, accent, "^", LineWidth=1.3, DisplayName="Flagged for review");
    legend(ax, Location="northwest");
end
text(ax, 0.72*top, 0.75*top, "Equal", Color=[0.4 0.4 0.4], Rotation=45);
axis(ax, "equal")
xlim(ax, [0 top])
ylim(ax, [0 top])
grid(ax, "on")
xlabel(ax, "Farthest exceeding point in front, within 3 degrees (km)")
ylabel(ax, "Farthest exceeding point behind, within 3 degrees (km)")
title(ax, sprintf("The zone reaches farther behind the antenna at %d of %d receivers", s.farther_behind, s.front_and_back_known));
subtitle(ax, sprintf("Median %.0f km in front and %.0f km behind. %s.", s.front_median_km, s.back_median_km, who));
files(end + 1) = finish(f, folder, "V2_front_back", sprintf("On an axis: no simulated point exceeds there. Behind, points start a median of %.0f km out, so a shorter zone reads as 0.", median(R.back_first_km, "omitnan")));

% V3: both sides of the antenna together, 10-degree windows
f = page([1000 640]);
ax = axes(f);
hold(ax, "on")
a = (0:10:180).';
p = NaN(19, 3);
for k = 0:18                                                  % 19 windows
    v = out.by_step_km(:, unique([k, mod(36 - k, 36)]) + 1);
    p(k + 1, :) = prctile(v(:), [10 50 90]);
end
ok = all(isfinite(p), 2);
fill(ax, [a(ok); flipud(a(ok))], [p(ok, 1); flipud(p(ok, 3))], gray, FaceAlpha=0.25, EdgeColor="none");
plot(ax, a, p(:, 2), "-", Color=accent, LineWidth=2);
text(ax, 100, 0.75*p(11, 3), "10th to 90th percentile", Color=[0.35 0.35 0.35], VerticalAlignment="top");
text(ax, 60, p(7, 2), "Median", Color=accent, VerticalAlignment="bottom", FontWeight="bold");
xlim(ax, [0 180])
xticks(ax, 0:30:180)
ylim(ax, [0 Inf])
grid(ax, "on")
xlabel(ax, "Angle off the main beam (degrees)")
ylabel(ax, "Farthest exceeding point (km)")
title(ax, sprintf("The median distance is %.0f km in the main beam and %.0f km straight behind", p(1, 2), p(19, 2)));
subtitle(ax, "Farthest point in each 10-degree window of each receiver, both sides together. " + who + ".");
files(end + 1) = finish(f, folder, "V3_distance_by_angle", "0 km: no simulated point exceeds. Away from the main beam, points start 1 to 15 km out, so a shorter zone reads as 0.");

% V4
f = page([1000 1250]);
tl = tiledlayout(f, 3, 2, TileSpacing="compact");
for k = 1:numel(out.groups)                                   % six panels
    ax = nexttile(tl);
    draw_stack(ax, out.groups(k), 150);
    title(ax, sprintf("%s: %d receivers", out.groups(k).name, out.groups(k).receivers), FontSize=11);
end
cb = colorbar(ax);
cb.Layout.Tile = "east";
cb.Label.String = "Share of receivers (%)";
title(tl, "The stack by band, ground height, and dish size", FontWeight="bold");
subtitle(tl, "One color scale. Each receiver is turned so its own antenna points up. " + who + ".");
files(end + 1) = finish(f, folder, "V4_groups", "The groups overlap: high ground and large dishes aren't independent.");

% V6
f = page([1100 720]);
gx = geoaxes(f);
hold(gx, "on")
ok = isfinite(R.front_km) & isfinite(R.back_km);
back = ok & R.back_km > R.front_km;
geoscatter(gx, R.latitude(ok & ~back), R.longitude(ok & ~back), 18, gray, "filled", DisplayName="Farther in front, or equal");
geoscatter(gx, R.latitude(back), R.longitude(back), 34, accent, "^", LineWidth=1.3, DisplayName="Farther behind");
gx.Scalebar.Visible = "off";
legend(gx, Location="southwest");
try
    geobasemap(gx, "streets-light")
catch
    geobasemap(gx, "grayland")                                % no internet: an offline basemap
end
title(gx, sprintf("Where the zone reaches farther behind the antenna: %d of %d receivers", nnz(back), nnz(ok)));
subtitle(gx, who + ". Real locations: keep private.");
files(end + 1) = finish(f, folder, "V6_map", "");

% V7
if ~isempty(out.people)
    f = page([1000 640]);
    ax = axes(f);
    bar(ax, 2.5:5:177.5, out.people/1e6, 1, FaceColor=gray, EdgeColor="w");
    xlim(ax, [0 180])
    xticks(ax, 0:30:180)
    grid(ax, "on")
    xlabel(ax, "Angle off the main beam (degrees)")
    ylabel(ax, "People inside the zones (millions)")
    title(ax, sprintf("%.0f%% of the people inside the zones are more than 90 degrees off the main beam", ...
        100*sum(out.people(19:36))/max(sum(out.people), 1)));
    subtitle(ax, sprintf("%.1f million people, each counted once. %s.", sum(out.people)/1e6, who));
    files(end + 1) = finish(f, folder, "V7_people_by_angle", "A tract inside several zones counts for the receiver with the largest margin there.");
end
files = files(:);
end

function f = page(sz)
f = figure(Visible="off", Color="w", Position=[50 50 sz], Theme="light");
end

function draw_stack(ax, st, half_km)
% Share map (%), main beam up, with rings every 50 km. Blank cells are white.
n = sqrt(numel(st.x));
z = 100*reshape(st.share, n, n);
v = st.x(1:n:end);
imagesc(ax, v, v, z, AlphaData=double(isfinite(z)));
axis(ax, "xy", "equal")
xlim(ax, half_km*[-1 1])
ylim(ax, half_km*[-1 1])
hold(ax, "on")
t = 0:360;
for r = 50:50:half_km
    plot(ax, r*sind(t), r*cosd(t), "-", Color=[0.45 0.45 0.45 0.6]);
    text(ax, r*sind(45), r*cosd(45), r + " km", Color=[0.25 0.25 0.25], FontSize=8);
end
plot(ax, 0, 0, "k^", MarkerFaceColor="k", MarkerSize=6);
colormap(ax, interp1([0 0.02 0.3 1], [1 1 1; 0.99 0.90 0.78; 0.90 0.45 0.10; 0.35 0.08 0.02], linspace(0, 1, 256)));
clim(ax, [0 100])
xlabel(ax, "Right of the antenna (km)")
ylabel(ax, "In front of the antenna (km)")
end

function file = finish(f, folder, name, note)
% The mark and the note, then the PNG
annotation(f, "textbox", [0 0 1 0.035], String=strip("DRAFT//PRE-DECISIONAL. " + note), EdgeColor="none", ...
    FontSize=8, Color=[0.3 0.3 0.3], HorizontalAlignment="center");
file = fullfile(folder, name + ".png");
exportgraphics(f, file, Resolution=150);
close(f);
end
