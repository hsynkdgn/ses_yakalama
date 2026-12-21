function root = projectRoot()
%PROJECTROOT Proje kök klasörünün tam yolu.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
end
