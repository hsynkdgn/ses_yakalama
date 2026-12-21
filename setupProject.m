function setupProject()
%SETUPPROJECT Proje klasörlerini MATLAB path'ine ekler.
%
%   setupProject
%
%   Her MATLAB oturumunda bir kez, proje kök klasöründen çalıştırın.

root = fileparts(mfilename('fullpath'));
folders = {'config', 'src', fullfile('src', 'io'), fullfile('src', 'analysis'), ...
           fullfile('src', 'review'), fullfile('src', 'extract'), ...
           fullfile('src', 'util'), 'tests'};
for k = 1:numel(folders)
    addpath(fullfile(root, folders{k}));
end

% Octave'da resample gibi fonksiyonlar signal paketindedir.
if exist('OCTAVE_VERSION', 'builtin')
    try
        pkg('load', 'signal');
    catch
        warning('setupProject:signal', 'Octave signal paketi yüklenemedi.');
    end
end

for d = {fullfile(root, 'data', 'raw'), fullfile(root, 'data', 'wav'), fullfile(root, 'output')}
    if ~exist(d{1}, 'dir')
        mkdir(d{1});
    end
end
fprintf('ses_yakalama hazır: %s\n', root);
end
