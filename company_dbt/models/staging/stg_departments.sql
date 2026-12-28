WITH aa AS (
  select * from {{ source( 'raw', 'departments') }}
)

select * from aa 