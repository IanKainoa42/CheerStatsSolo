import pandas as pd
import pytest
from pipeline.security import sanitize_csv_injection
import sys
import os

# Add current directory to python path
sys.path.append(os.getcwd())

def test_vectorization_vs_apply():
    # Test cases:
    # 1. Pure string column (happy path)
    # 2. Mixed type column (int, str, None)
    # 3. Pure int column typed as object (edge case for .str)
    # 4. Pure None column (edge case)

    data = {
        'happy': ['safe', '=bad', '+bad', '-bad', '@bad', '  =bad  ', 'good'], # 7
        'mixed': ['safe', 123, None, '=bad', -5, '+bad', 'last'], # 7
        'pure_int_obj': [1, 2, 3, 4, 5, 6, 7], # 7
        'pure_none': [None] * 7 # 7
    }

    df = pd.DataFrame(data)
    # Ensure pure_int_obj is object dtype
    df['pure_int_obj'] = df['pure_int_obj'].astype('object')

    # Expected behavior using original apply logic
    expected_df = df.copy()
    for col in expected_df.columns:
        expected_df[col] = expected_df[col].apply(sanitize_csv_injection)

    # Now implement proposed vectorization logic on df (in-place)
    dangerous_starts = ('=', '+', '-', '@')

    for col in df.columns:
        try:
            # Check if column contains dangerous starts (vectorized)
            # na=False handles NaNs gracefully (returns False)
            mask = df[col].str.strip().str.startswith(dangerous_starts, na=False)

            if mask.any():
                # Prepend ' to matching rows
                # .astype(str) ensures concatenation works, though mask implies they are strings
                df.loc[mask, col] = "'" + df.loc[mask, col].astype(str)

        except AttributeError:
            # Fallback for columns that are object type but contain non-strings (e.g. pure int)
            # This happens if .str accessor is used on column with NO strings (inferred as int/float content despite object dtype)
            # In this test, 'pure_int_obj' might hit this if Pandas is strict.
            # But let's see. If .str fails, we fallback.
            df[col] = df[col].apply(sanitize_csv_injection)

    # Compare
    pd.testing.assert_frame_equal(df, expected_df)
    print("Verification successful: Vectorized logic matches apply logic.")

if __name__ == "__main__":
    test_vectorization_vs_apply()
