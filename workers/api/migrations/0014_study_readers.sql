-- Materiais de estudo e manuais passam a usar o leitor nativo.
UPDATE church_files SET reader = 'study' WHERE type = 'link' AND reader IS NULL;
UPDATE church_files SET reader = 'study:https://www.churchofjesuschrist.org/study/manual/preach-my-gospel-2023?lang=por' WHERE id = 'pregar-meu-evangelho';
UPDATE church_files SET reader = 'study:https://www.churchofjesuschrist.org/study/manual/for-the-strength-of-youth?lang=por' WHERE id = 'forca-dos-jovens';
UPDATE church_files SET reader = 'study:https://www.churchofjesuschrist.org/study/scriptures/the-family-a-proclamation-to-the-world?lang=por' WHERE id = 'familia-proclamacao';
UPDATE church_files SET reader = 'study:https://www.churchofjesuschrist.org/study/manual/family-guidebook?lang=por' WHERE id = 'guia-da-familia';
