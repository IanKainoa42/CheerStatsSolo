import unittest
from unittest.mock import MagicMock, patch, ANY
import pandas as pd
from datetime import datetime
from pipeline.loader import Loader
from pipeline.models import Skill, Attempt

class TestLoaderPerformance(unittest.TestCase):
    def setUp(self):
        self.mock_session = MagicMock()
        self.mock_session_factory = MagicMock(return_value=self.mock_session)
        self.loader = Loader(self.mock_session_factory)

    def test_load_data_bulk_skill_creation(self):
        # Create a DataFrame with 3 attempts, 2 new skills, 1 existing skill
        data = [
            # Skill 1 (New)
            {
                'user_id': 'u1', 'name': 'NewSkill1', 'category': 'C1',
                'difficulty': 'Intermediate', 'level': 3,
                'timestamp': datetime(2023, 1, 1, 10, 0, 0),
                'outcome': 'HIT', 'score': 10.0, 'notes': 'n1'
            },
            # Skill 2 (New)
            {
                'user_id': 'u1', 'name': 'NewSkill2', 'category': 'C1',
                'difficulty': 'Intermediate', 'level': 3,
                'timestamp': datetime(2023, 1, 1, 10, 5, 0),
                'outcome': 'MISS', 'score': 0.0, 'notes': 'n2'
            },
            # Skill 1 (New - Repeat)
            {
                'user_id': 'u2', 'name': 'NewSkill1', 'category': 'C1',
                'difficulty': 'Intermediate', 'level': 3,
                'timestamp': datetime(2023, 1, 1, 11, 0, 0),
                'outcome': 'HIT', 'score': 10.0, 'notes': 'n3'
            },
            # Skill 3 (Existing)
            {
                'user_id': 'u1', 'name': 'ExistingSkill', 'category': 'C2',
                'difficulty': 'Advanced', 'level': 6,
                'timestamp': datetime(2023, 1, 1, 12, 0, 0),
                'outcome': 'HIT', 'score': 10.0, 'notes': 'n4'
            }
        ]
        df = pd.DataFrame(data)

        # Mock existing skills query
        # session.execute(stmt).scalars().all()
        existing_skill = Skill(name='ExistingSkill', category='C2', id='exist_id')
        self.mock_session.execute.return_value.scalars.return_value.all.return_value = [existing_skill]

        # Mock existing attempts query (empty result implies all are new attempts)
        # The second execute call is for existing attempts
        # We need to distinguish between the two execute calls
        # 1st call: Select Skills
        # 2nd call: Select Attempts

        # We can simulate this by side_effect on execute
        def execute_side_effect(stmt):
            # Check if stmt is selecting Skills or Attempts
            # This is tricky with SQLAlchemy constructs, but we can return different mocks
            # based on call count if we assume order
            return MagicMock()

        # Let's just mock the results in order using side_effect on the result chain
        # 1. Skills result
        mock_result_skills = MagicMock()
        mock_result_skills.scalars.return_value.all.return_value = [existing_skill]

        # 2. Attempts result
        mock_result_attempts = MagicMock()
        mock_result_attempts.all.return_value = [] # No existing attempts

        self.mock_session.execute.side_effect = [mock_result_skills, mock_result_attempts]

        # Call load_data
        self.loader.load_data(df)

        # Verification

        # 1. Verify existing skills query was made
        self.assertEqual(self.mock_session.execute.call_count, 2)

        # 2. Verify new skills were added in bulk
        # We expect 2 new skills (NewSkill1, NewSkill2). NewSkill1 is repeated in data but should be created once.
        self.assertTrue(self.mock_session.add_all.called)
        args, _ = self.mock_session.add_all.call_args
        new_skills_list = args[0]
        self.assertEqual(len(new_skills_list), 2)

        names = sorted([s.name for s in new_skills_list])
        self.assertEqual(names, ['NewSkill1', 'NewSkill2'])

        # 3. Verify flush was called exactly once (to generate IDs for new skills)
        self.assertEqual(self.mock_session.flush.call_count, 1)

        # 4. Verify bulk save of attempts
        # We expect 4 attempts
        self.assertTrue(self.mock_session.bulk_insert_mappings.called)
        args_attempts, _ = self.mock_session.bulk_insert_mappings.call_args
        attempts_list = args_attempts[1]
        self.assertEqual(len(attempts_list), 4)

        # 5. Verify commit
        self.assertTrue(self.mock_session.commit.called)

if __name__ == '__main__':
    unittest.main()
