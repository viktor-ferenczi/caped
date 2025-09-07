import os.path

import cv2
import numpy as np

# Compatibility
np.bool_ = np.bool_


class C:
    IS_RUNNING_ON_KAGGLE_NOTEBOOK = os.path.isdir('/kaggle')

    BASE_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..'))

    DATA_DIR = os.path.join(BASE_DIR, 'data')
    assert os.path.isdir(DATA_DIR)

    OUTPUT_DIR = os.path.join(DATA_DIR, 'output')

    TMP_DIR = '/kaggle/temp' if IS_RUNNING_ON_KAGGLE_NOTEBOOK else os.environ.get('RAMDISK', '/tmp')
    assert os.path.isdir(TMP_DIR)

    COMPETITION_DIR = '/kaggle/input/arc-prize-2025' if IS_RUNNING_ON_KAGGLE_NOTEBOOK else os.path.join(BASE_DIR, 'data', 'competition')

    KAGGLE_TRAINING_CHALLENGES_PATH = os.path.join(COMPETITION_DIR, 'arc-agi_training_challenges.json')
    KAGGLE_TRAINING_SOLUTIONS_PATH = os.path.join(COMPETITION_DIR, 'arc-agi_training_solutions.json')

    KAGGLE_EVALUATION_CHALLENGES_PATH = os.path.join(COMPETITION_DIR, 'arc-agi_evaluation_challenges.json')
    KAGGLE_EVALUATION_SOLUTIONS_PATH = os.path.join(COMPETITION_DIR, 'arc-agi_evaluation_solutions.json')

    KAGGLE_TEST_CHALLENGES_PATH = os.path.join(COMPETITION_DIR, 'arc-agi_test_challenges.json')
    KAGGLE_TEST_SUBMISSION_PATH = 'submission.json' if IS_RUNNING_ON_KAGGLE_NOTEBOOK else os.path.join(OUTPUT_DIR, 'submission.json')

    TEST_PROGRAMS_DIR = os.path.join(DATA_DIR, 'test_programs')
    RUST_TEST_DATA_DIR = os.path.abspath(os.path.join(DATA_DIR, 'test_data'))
    DUMP_TEST_DATA_FOR_RUST = True

    GRID_ATLAS_PATH = os.path.join(DATA_DIR, 'graphics', 'Atlas.png')
    GRID_ATLAS_SHAPE_IN_CELLS = (11, 27)
    GRID_ATLAS_INTERPOLATION = cv2.INTER_AREA

    ARRAY_PADDING_COLOR = (64, 0, 64, 255) # BGRA

    IMAGE_DIR = os.path.join(DATA_DIR, 'images')
    CAPED_DATA_DIR = os.path.join(OUTPUT_DIR, 'caped')
