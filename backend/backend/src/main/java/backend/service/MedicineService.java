package backend.service;


import backend.dto.MedicineRequest;
import backend.dto.MedicineResponse;
import backend.dto.PageResponse;
import backend.entity.Category;
import backend.entity.Medicine;
import backend.exception.DuplicateResourceException;
import backend.exception.ResourceNotFoundException;
import backend.repository.CategoryRepository;
import backend.repository.MedicineRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class MedicineService {

    private final MedicineRepository medicineRepository;
    private final CategoryRepository categoryRepository;

    @Transactional
    public MedicineResponse create(MedicineRequest request) {
        String name = request.name().trim();
        if (medicineRepository.existsByNameIgnoreCaseAndPackSize(name, request.packSize())) {
            throw new DuplicateResourceException(
                    "This medicine is already available in this pack size.: " + name);
        }
        Medicine medicine = new Medicine();
        applyRequest(medicine, request);
        return toResponse(medicineRepository.save(medicine));
    }

    @Transactional(readOnly = true)
    public PageResponse<MedicineResponse> search(String keyword, int page, int size) {
        int safeSize = Math.min(Math.max(size, 1), 100);
        Pageable pageable = PageRequest.of(Math.max(page, 0), safeSize, Sort.by("name"));
        Page<MedicineResponse> result =
                medicineRepository.search(keyword.trim(), pageable).map(this::toResponse);
        return PageResponse.from(result);
    }

    @Transactional(readOnly = true)
    public MedicineResponse getById(Long id) {
        return toResponse(findOrThrow(id));
    }

    @Transactional
    public MedicineResponse update(Long id, MedicineRequest request) {
        Medicine medicine = findOrThrow(id);
        String name = request.name().trim();
        if (medicineRepository.existsByNameIgnoreCaseAndPackSizeAndIdNot(name, request.packSize(), id)) {
            throw new DuplicateResourceException(
                    "Another medicine with this name and pack size is already available.: " + name);
        }
        applyRequest(medicine, request);
        return toResponse(medicineRepository.save(medicine));
    }

    // Delete nahi, sirf band (soft delete): purani bills/batches mein yeh dawai juri rehti hai
    @Transactional
    public void deactivate(Long id) {
        Medicine medicine = findOrThrow(id);
        medicine.setActive(false);
        medicineRepository.save(medicine);
    }

    private Medicine findOrThrow(Long id) {
        return medicineRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Didn't get the medicine, id: " + id));
    }

    private void applyRequest(Medicine medicine, MedicineRequest request) {
        Category category = null;
        if (request.categoryId() != null) {
            category = categoryRepository.findById(request.categoryId())
                    .orElseThrow(() -> new ResourceNotFoundException(
                            "Didn't get the category, id: " + request.categoryId()));
        }
        medicine.setName(request.name().trim());
        medicine.setGenericName(request.genericName());
        medicine.setManufacturer(request.manufacturer());
        medicine.setCategory(category);
        medicine.setHsnCode(request.hsnCode());
        medicine.setGstPercent(request.gstPercent());
        medicine.setScheduleType(request.scheduleType());
        medicine.setPackSize(request.packSize());
        medicine.setReorderLevel(request.reorderLevel());
    }

    private MedicineResponse toResponse(Medicine m) {
        Category c = m.getCategory();
        return new MedicineResponse(
                m.getId(),
                m.getName(),
                m.getGenericName(),
                m.getManufacturer(),
                c != null ? c.getId() : null,
                c != null ? c.getName() : null,
                m.getHsnCode(),
                m.getGstPercent(),
                m.getScheduleType(),
                m.getPackSize(),
                m.getReorderLevel(),
                m.getActive());
    }
}
