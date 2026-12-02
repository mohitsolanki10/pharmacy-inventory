package backend.repository;

import backend.entity.Medicine;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface MedicineRepository extends JpaRepository<Medicine, Long> {

    @EntityGraph(attributePaths = "category")
    @Query("""
            SELECT m FROM Medicine m
            WHERE m.active = true
              AND (LOWER(m.name) LIKE LOWER(CONCAT('%', :keyword, '%'))
                   OR LOWER(m.genericName) LIKE LOWER(CONCAT('%', :keyword, '%')))
            """)
    Page<Medicine> search(@Param("keyword") String keyword, Pageable pageable);

    boolean existsByNameIgnoreCaseAndPackSize(String name, String packSize);

    boolean existsByNameIgnoreCaseAndPackSizeAndIdNot(String name, String packSize, Long id);
}