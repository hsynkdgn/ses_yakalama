function tests = testPipeline
%TESTPIPELINE Uçtan uca MATLAB testleri (tablo, xlsx, onay, kesim).
%
%   results = runtests('tests')          % proje kökünden
%   results = runtests('testPipeline')
%
%   Sentetik kayıtla çalışır; gerçek veri gerekmez. Octave'da çalışmaz
%   (matlab.unittest ve table yok); Octave için smokeTestCore kullanın.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
setupProject();
tc.TestData.tmp = tempname();
mkdir(tc.TestData.tmp);
[x, fs, truth] = makeSyntheticRecording();
tc.TestData.wav = fullfile(tc.TestData.tmp, 'synth.wav');
audiowrite(tc.TestData.wav, x, fs, 'BitsPerSample', 24);
tc.TestData.fs = fs;
tc.TestData.truth = truth;
end

function teardownOnce(tc)
if exist(tc.TestData.tmp, 'dir')
    rmdir(tc.TestData.tmp, 's');
end
end

function res = analyzeInto(tc, name)
out = fullfile(tc.TestData.tmp, name);
res = analyzeRecording(tc.TestData.wav, 'OutputDir', out);
end

function testCoreSmoke(tc)
tc.verifyTrue(smokeTestCore());
end

function testAnalyzeWritesReview(tc)
res = analyzeInto(tc, 'a1');
tc.verifyTrue(exist(res.reviewFile, 'file') == 2);
T = readReviewTable(res.reviewFile);
tc.verifyEqual(height(T), numel(res.segments));
tc.verifyTrue(all(isnan(T.approved)), 'approve başlangıçta boş olmalı');
tc.verifyEqual(T.Properties.VariableNames(1:numel(reviewColumnNames())), reviewColumnNames());
tc.verifyTrue(any(strcmp(T.label, 'pilot_speech')));
tc.verifyTrue(any(strcmp(T.label, 'radio_rx')));
tc.verifyTrue(any(strcmp(T.label, 'pilot_mic_noise')));
end

function testExtractApproved(tc)
res = analyzeInto(tc, 'a2');
T0 = readtable(res.reviewFile, 'Sheet', 'segments', 'TextType', 'char');
isPilot = strcmp(T0.label, 'pilot_speech');
T0.approve = nan(height(T0), 1);
T0.approve(isPilot) = 1;
writetable(T0, res.reviewFile, 'Sheet', 'segments');

M = extractSegments(res.reviewFile);
tc.verifyEqual(height(M), sum(isPilot));
for k = 1:height(M)
    tc.verifyTrue(exist(M.file{k}, 'file') == 2);
    ai = audioinfo(M.file{k});
    tc.verifyEqual(ai.SampleRate, tc.TestData.fs);
    tc.verifyEqual(ai.BitsPerSample, 24);
end
tc.verifyTrue(exist(fullfile(fileparts(res.reviewFile), 'segments', 'pilot_speech'), 'dir') == 7);
tc.verifyTrue(exist(fullfile(fileparts(res.reviewFile), 'synth_manifest.csv'), 'file') == 2);
end

function testOverridesAndTextApprove(tc)
res = analyzeInto(tc, 'a3');
T0 = readtable(res.reviewFile, 'Sheet', 'segments', 'TextType', 'char');
h = height(T0);
k = find(strcmp(T0.label, 'pilot_mic_noise'), 1);
T0.approve = repmat({''}, h, 1);
T0.approve{k} = 'E';
T0.label_override = repmat({''}, h, 1);
T0.label_override{k} = 'cabin_noise_test';
T0.start_override_s = repmat({''}, h, 1);
T0.start_override_s{k} = sec2hms(T0.start_s(k) + 0.5);
writetable(T0, res.reviewFile, 'Sheet', 'segments');

T = readReviewTable(res.reviewFile);
tc.verifyEqual(T.approved(k), 1);
tc.verifyEqual(sum(T.approved == 1), 1);
tc.verifyEqual(T.final_label{k}, 'cabin_noise_test');
tc.verifyEqual(T.final_start_s(k), T0.start_s(k) + 0.5, 'AbsTol', 1e-3);

M = extractSegments(res.reviewFile);
tc.verifyEqual(height(M), 1);
tc.verifyEqual(M.label{1}, 'cabin_noise_test');
end

function testAutoModeRespectsRejections(tc)
res = analyzeInto(tc, 'a4');
T0 = readtable(res.reviewFile, 'Sheet', 'segments', 'TextType', 'char');
cand = ismember(T0.label, {'pilot_speech', 'pilot_mic_noise'});
first = find(cand, 1);
T0.approve = nan(height(T0), 1);
T0.approve(first) = 0;
writetable(T0, res.reviewFile, 'Sheet', 'segments');
M = extractSegments(res.reviewFile, 'Mode', 'auto');
tc.verifyEqual(height(M), sum(cand) - 1);
tc.verifyFalse(ismember(T0.id(first), M.id));
end

function testIdsOption(tc)
res = analyzeInto(tc, 'a5');
M = extractSegments(res.reviewFile, 'Ids', [2 3]);
tc.verifyEqual(sort(M.id)', [2 3]);
end

function testReviewNotOverwritten(tc)
out = fullfile(tc.TestData.tmp, 'a6');
r1 = analyzeRecording(tc.TestData.wav, 'OutputDir', out);
r2 = analyzeRecording(tc.TestData.wav, 'OutputDir', out);
tc.verifyNotEqual(r1.reviewFile, r2.reviewFile);
r3 = analyzeRecording(tc.TestData.wav, 'OutputDir', out, 'Overwrite', true);
tc.verifyEqual(r3.reviewFile, r1.reviewFile);
end

function testWavPassthrough(tc)
w = convertVideoToWav(tc.TestData.wav);
tc.verifyEqual(w, tc.TestData.wav);
end

function testCsvReview(tc)
cfg = defaultConfig();
cfg.review.format = 'csv';
out = fullfile(tc.TestData.tmp, 'a7');
res = analyzeRecording(tc.TestData.wav, 'OutputDir', out, 'Config', cfg);
T = readReviewTable(res.reviewFile);
tc.verifyEqual(height(T), numel(res.segments));
end
